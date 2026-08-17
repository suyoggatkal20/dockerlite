#!/bin/bash

SIMPLE_CONTAINER_ROOT=container_root

mkdir -p $SIMPLE_CONTAINER_ROOT

gcc -o container_prog container_prog.c

## Subtask 1: Execute in a new root filesystem

cp container_prog $SIMPLE_CONTAINER_ROOT/

# 1.1: Copy any required libraries to execute container_prog to the new root container filesystem 

mkdir -p $SIMPLE_CONTAINER_ROOT/lib/x86_64-linux-gnu
mkdir -p $SIMPLE_CONTAINER_ROOT/lib64

cp /lib/x86_64-linux-gnu/libc.so.6 $SIMPLE_CONTAINER_ROOT/lib/x86_64-linux-gnu/
cp /lib/x86_64-linux-gnu/libtinfo.so.6 $SIMPLE_CONTAINER_ROOT/lib/x86_64-linux-gnu/
cp /lib64/ld-linux-x86-64.so.2 $SIMPLE_CONTAINER_ROOT/lib64/

echo -e "\n\e[1;32mOutput Subtask 2a\e[0m"
# 1.2: Execute container_prog in the new root filesystem using chroot. You should pass "subtask1" as an argument to container_prog
chroot $SIMPLE_CONTAINER_ROOT /container_prog subtask1


echo "__________________________________________"
echo -e "\n\e[1;32mOutput Subtask 2b\e[0m"
## Subtask 2: Execute in a new root filesystem with new PID and UTS namespace
# The pid of container_prog process should be 1
# You should pass "subtask2" as an argument to container_prog

unshare -f -p -u --mount-proc chroot $SIMPLE_CONTAINER_ROOT /container_prog subtask2


echo -e "\nHostname in the host: $(hostname)"


## Subtask 3: Execute in a new root filesystem with new PID, UTS and IPC namespace + Resource Control
# Create a new cgroup and set the max CPU utilization to 50% of the host CPU. (Consider only 1 CPU core)



echo "__________________________________________"
echo -e "\n\e[1;32mOutput Subtask 2c\e[0m"
# Assign pid to the cgroup such that the container_prog runs in the cgroup
# Run the container_prog in the new root filesystem with new PID, UTS and IPC namespace
# You should pass "subtask1" as an argument to container_prog

mkdir -p /sys/fs/cgroup/container_grp
echo "50000 100000" > /sys/fs/cgroup/container_grp/cpu.max
mkdir -p $SIMPLE_CONTAINER_ROOT/bin
cp -r /usr/bin/bash $SIMPLE_CONTAINER_ROOT/bin
mkdir -p $SIMPLE_CONTAINER_ROOT/sys
mount --bind /sys $SIMPLE_CONTAINER_ROOT/sys
mount --bind /sys/fs/cgroup $SIMPLE_CONTAINER_ROOT/sys/fs/cgroup
sudo unshare -f -p -u --mount-proc bash -c "echo \$\$ > /sys/fs/cgroup/container_grp/cgroup.procs
                                            chroot $SIMPLE_CONTAINER_ROOT /container_prog subtask3"


# Remove the cgroup
sudo rmdir /sys/fs/cgroup/container_grp

# If mounted dependent libraries, unmount them, else ignore

cd $SIMPLE_CONTAINER_ROOT/
sudo rm  container_prog
sudo rm -r lib64/
sudo rm -r lib
sudo rm -r bin
sudo umount sys/fs/cgroup
sudo umount sys
rmdir sys
cd ..
sudo rm  container_prog
