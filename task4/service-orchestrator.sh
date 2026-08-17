#!/bin/bash

# Complete this script to deploy external-service and counter-service in two separate containers
# You will be using the conductor tool that you completed in task 3.

# Creating link to the tool within this directory
ln -s ../task3/conductor.sh conductor.sh
ln -s ../task3/setup.sh setup.sh

# use the above scripts to accomplish the following actions -

# Logical actions to do:
# 1. Build images for the containers
sudo ./conductor.sh build img_cs csfile
echo "CS Imgage build..."
sudo ./conductor.sh build img_es esfile
echo "ES Imgage build..."

# 2. Run two containers say es-cont and cs-cont which should run in background. Tip: to keep the container running
#    in background you should use a init program that will not interact with the terminal and will not
#    exit. e.g. sleep infinity, tail -f /dev/null

sudo ./conductor.sh run img_cs cs-cont "sleep infinity" &
echo "CS Container build..."
sudo ./conductor.sh run img_es es-cont "sleep infinity" &
echo "ES Container build..."

sleep 2




# 3. Configure network such that:
#    3.a: es-cont is connected to the internet and es-cont has its port 8080 forwarded to port 3000 of the host
    sudo ./conductor.sh addnetwork es-cont --internet -e 8080-3000

#    3.b: cs-cont is connected to the internet and does not have any port exposed
    sudo ./conductor.sh addnetwork cs-cont --internet

#    3.c: peer network is setup between es-cont and cs-cont
    sudo ./conductor.sh peer es-cont cs-cont

# 5. Get ip address of cs-cont. You should use script to get the ip address. 
#    You can use ip interface configuration within the host to get ip address of cs-cont or you can 
#    exec any command within cs-cont to get it's ip address
    CS_IP=$(sudo ./conductor.sh exec cs-cont -- ip -4 addr show cs-cont-inside | awk '/inet / {print $2 }' | cut -d'/' -f1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+' | tr -d '[:space:]')
    echo "CS IP ADDRESS: ${CS_IP}"
    if [[ -z "${CS_IP}" ]]; then
        echo "Error: Can Not retrive IP!"
    else
        address="http://${CS_IP}:8080"
        echo "ADDRESS: $address"
    fi
# 6. Within cs-cont launch the counter service using exec [path to counter-service directory within cs-cont]/run.sh
    sudo ./conductor.sh exec cs-cont "/counter-service/counter-service 8080 5" > /dev/null 2>&1 &

# 7. Within es-cont launch the external service using exec [path to external-service directory within es-cont]/run.sh
    
    sudo ./conductor.sh exec es-cont "python3 /external-service/app.py $address" > /dev/null 2>&1 &

# 8. Within your host system open/curl the url: http://localhost:3000 to verify output of the service
# 9. On any system which can ping the host system open/curl the url: `http://<host-ip>:3000` to verify
#    output of the service

# Commands for managing images and containers
# ./conductor.sh stop cs-cont
# ./conductor.sh stop es-cont

# ./conductor.sh rmi img_cs
# ./conductor.sh rmi img_es

# rm setup.sh conductor.sh