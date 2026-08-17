# DockerLite: Container Runtime from Scratch

DockerLite is a lightweight, custom container runtime and orchestration manager built from scratch in C and Bash. This project is designed to demystify containerization by directly leveraging low-level Linux kernel primitives—such as namespaces, cgroups, `chroot`, OverlayFS, virtual Ethernet (`veth`) pairs, and `iptables` rules—to build, run, isolate, network, and orchestrate containerized applications.

---

## 🚀 Key Features

* **Namespace Isolation**: Full isolation of UTS, PID, NET, MNT, and IPC namespaces using system calls like `clone()` and `setns()`, and tools like `unshare` and `nsenter`.
* **Filesystem Jail**: Chroot jail implementation with dynamic resolution and copying of system libraries (`libc`, `ld-linux`, `libtinfo`).
* **Resource Limitation (Cgroups v2)**: Restricts container CPU utilization utilizing control groups (`cgroups`), limiting consumption to a configurable percentage of a single CPU core.
* **OverlayFS Layered File System**: An image-building pipeline featuring multi-layer stacking (`lowerdir`, `upperdir`, `workdir`, `merged`) with layer caching for rapid rebuilds.
* **Network Virtualization**:
  * Dual-peer virtual Ethernet (`veth`) bridge connections between host and containers.
  * Inbound traffic forwarding (Port Exposing) via `iptables DNAT` rules.
  * Outbound internet access via `iptables MASQUERADE` (NAT).
  * Inter-container communication (Peering) via customized forwarding rules.
* **Orchestrator**: Simple multi-container deployment orchestrator automating building, networking, dynamic IP resolution, and execution of dependent microservices.

---

## 🏗️ Architecture Overview

The diagram below depicts the system topology of DockerLite, detailing how the custom container runtime integrates Linux namespaces, cgroups, OverlayFS, and bridge networking with NAT and port-forwarding:

```mermaid
graph TD
    subgraph Host Network Namespace
        HostEth[Host Ethernet: enp0s3]
        IPTables{iptables NAT & FORWARD}
        HostEth --- IPTables
        
        subgraph Port Forwarding
            HostPort[Host Port 3000]
        end
    end

    subgraph Container 1: es-cont
        direction TB
        subgraph Namespaces [UTS, PID, NET, MNT, IPC]
            Flask[Flask Python App: App.py\nPort: 8080]
        end
        Cgroup1[Cgroup: container_grp\nLimit: 50% CPU]
        Overlay1[OverlayFS Rootfs\nlower/upper/work]
        
        Flask --- Cgroup1
        Flask --- Overlay1
    end

    subgraph Container 2: cs-cont
        direction TB
        subgraph Namespaces2 [UTS, PID, NET, MNT, IPC]
            Civet[Civetweb C App: counter-service\nPort: 8080]
        end
        Cgroup2[Cgroup: container_grp\nLimit: 50% CPU]
        Overlay2[OverlayFS Rootfs\nlower/upper/work]

        Civet --- Cgroup2
        Civet --- Overlay2
    end

    veth_es_out[es-cont-outside] <--> veth_es_in[es-cont-inside]
    veth_cs_out[cs-cont-outside] <--> veth_cs_in[cs-cont-inside]

    IPTables <--> veth_es_out
    IPTables <--> veth_cs_out

    veth_es_in <--> Flask
    veth_cs_in <--> Civet

    HostPort -.->|DNAT Forward| IPTables
    IPTables -.->|Exposed Port 8080| Flask
    Flask ===>|HTTP /get_and_increment_counter| Civet
```

---

## 📁 Directory Structure

```text
.
├── task1/
│   └── namespace_prog.c        # UTS and PID namespace isolation using C clone & setns
├── task2/
│   └── simple_container.sh     # Manual chroot, unshare, and cgroup CPU control script
├── task3/
│   ├── conductor.sh            # Main custom container runtime engine
│   └── setup.sh                # Configuration parameters, suites, and mirrors
├── task4/
│   ├── csfile                  # Build file recipe for counter-service
│   ├── esfile                  # Build file recipe for external-service
│   └── service-orchestrator.sh # Deploy and link services via Conductor
└── README.md                   # Project Documentation
```

---

## 🛠️ Deep Dive: Implementation Details

### Task 1: Namespace Isolation in C
- **Objective**: Explore kernel namespaces natively via C system calls.
- **Implementation** (`task1/namespace_prog.c`):
  - Uses `clone()` with flags `CLONE_NEWUTS | CLONE_NEWPID` to spawn a child process (`Child1`) inside its own isolated UTS and PID namespaces.
  - Spawns a second process (`Child2`) that utilizes `setns()` to join the established UTS namespace of `Child1` by reading the namespace fd from `/proc/<child1_pid>/ns/uts`.
  - Coordinates process execution order using a UNIX pipe.

### Task 2: Manual Containerization & cgroups Limit
- **Objective**: Manually build a chroot jail, isolate namespaces, and enforce resource limits.
- **Implementation** (`task2/simple_container.sh`):
  - **Chroot Jail**: Sets up a directory root `container_root`, identifies and copies necessary libraries (`libc.so.6`, `libtinfo.so.6`, `ld-linux-x86-64.so.2`) using a custom path mapper, and chroots into the environment.
  - **Namespaces**: Launches the program using `unshare -f -p -u --mount-proc` to isolate the PID and UTS namespaces (re-mounting `/proc` inside so the container's PID is `1`).
  - **Cgroups Resource Control**: Configures a Cgroup v2 folder (`/sys/fs/cgroup/container_grp`), limits the CPU quota (`50000 100000` inside `cpu.max` for a 50% CPU allocation), and assigns the container process ID to `cgroup.procs`.

### Task 3: Conductor - Custom Container Runtime
The core of the project is `conductor.sh`, which mirrors standard container managers (like Docker):

* **Image Building (`build`)**: Parses a recipe file (e.g. `Conductorfile`). It downloads base operating system filesystems using `debootstrap` (supports Debian and Ubuntu).
* **Layering System**: Employs **OverlayFS** to implement read-only base layers (`lowerdir`), read-write container layers (`upperdir`), and work directories (`workdir`). The layers are cached, preventing repetitive debootstrap downloads.
* **Process Isolation (`run`/`exec`)**: Spawns container shells using namespaces (`unshare -f -p -u -n -i --kill-child --mount-proc`). Allows running execution sessions inside active containers using `nsenter`.
* **Network Virtualization (`addnetwork`)**:
  - Dynamically configures a `veth` pair (`<cntr>-inside` and `<cntr>-outside`).
  - Moves the inside interface into the container's network namespace.
  - Generates subnet routing tables to connect host and container.
  - Configures outbound connectivity (NAT) via `iptables MASQUERADE`.
  - Implements port forwarding via `iptables PREROUTING -j DNAT` rules to expose services.
* **Peering (`peer`)**: Hooks up container interfaces using `iptables FORWARD` rules to permit direct inter-container traffic.

### Task 4: Service Orchestration
- **Objective**: Automate the build, deployment, and connection of microservices.
- **Orchestration Workflow** (`task4/service-orchestrator.sh`):
  1. Builds `img_cs` using recipe file `csfile` (compiles a multi-threaded C Civetweb counter microservice).
  2. Builds `img_es` using recipe file `esfile` (installs python3, flask, and requests for the web frontend).
  3. Launches both containers in the background with `sleep infinity` as their PID 1/Init process.
  4. Attaches network namespaces to the internet and sets up a peer network between them.
  5. Forwards external Host Port 3000 to Flask Port 8080 in the `es-cont` container.
  6. Automatically queries the container's interface inside the netns to fetch the dynamic IP of `cs-cont`.
  7. Injects the IP address into the Flask application config and spawns the services using `exec`.

---

## ⚙️ Installation & Prerequisites

To run this project, you will need a Linux environment with root access and the following packages installed:

```bash
# Update package list and install required system utilities
sudo apt-get update
sudo apt-get install -y iproute2 ping iptables procps debootstrap build-essential python3 python3-flask python3-requests
```

---

## 📖 Usage Guide

Ensure all scripts have executable permissions:
```bash
chmod +x task2/simple_container.sh task3/conductor.sh task3/setup.sh task4/service-orchestrator.sh
```

### Running Task 1 (C Namespaces)
```bash
gcc task1/namespace_prog.c -o namespace_prog
./namespace_prog
```

### Running Task 2 (Manual Container & Cgroup)
```bash
cd task2
# Note: Requires sudo to setup cgroups and bind mounts
sudo ./simple_container.sh
cd ..
```

### Using Conductor (Task 3 CLI Commands)
The Conductor tool supports the following subcommands (must run as root/sudo):

```bash
# Build a base image using a Conductorfile recipe
sudo ./task3/conductor.sh build <image-name> <conductor-file>

# List locally cached images
sudo ./task3/conductor.sh images

# Run a container from an image
sudo ./task3/conductor.sh run <image-name> <container-name> -- [init-command]

# List active containers
sudo ./task3/conductor.sh ps

# Execute a command inside a running container
sudo ./task3/conductor.sh exec <container-name> -- [command] [args...]

# Configure network for a container (with internet access and port forwarding)
sudo ./task3/conductor.sh addnetwork <container-name> --internet -e <inner-port>-<outer-port>

# Inter-connect two containers (peering)
sudo ./task3/conductor.sh peer <container-name-A> <container-name-B>

# Stop and clean up a container
sudo ./task3/conductor.sh stop <container-name>

# Remove an image
sudo ./task3/conductor.sh rmi <image-name>

# Clear all cached build layers
sudo ./task3/conductor.sh rmcache
```

### Launching Orchestration (Task 4)
To automatically deploy the double-container web app:

```bash
cd task4
# Execute the orchestrator
sudo ./service-orchestrator.sh
```

To verify, curl the host endpoint from the host or any machine in the subnet:
```bash
curl http://localhost:3000
```
*Expected Output:*
`Hello CS695 Explorers! You have sent request to this container X times.` (where X increments with each reload).

To clean up the orchestration deployment:
```bash
sudo ./conductor.sh stop cs-cont
sudo ./conductor.sh stop es-cont
sudo ./conductor.sh rmi img_cs
sudo ./conductor.sh rmi img_es
rm setup.sh conductor.sh
```
