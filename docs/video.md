Recording:
1. Architecture overview
2. Demo scan gate

```sh
cd /opt/platform/pipeline
set -a; . cosign/.env; set +a # add password to env
docker login registry.lab.local:5000
./build-scan-sign.sh web v1.0.0 # clean
./scan-gate-demo.sh  web # bad for demo

# add dependencies to mirror
./mirror-sign.sh postgres:16.4-alpine registry.lab.local:5000/postgres:16.4
./mirror-sign.sh caddy:2.8-alpine registry.lab.local:5000/caddy:2.8
```

Then to deploy and re-scan and stuff just run this on the docker host:
```sh
docker login registry.lab.local:5000
./deploy-gate.sh
```

3. Demo signature check
```sh
./signature-check-demo.sh
batcat signature-check-demo.sh
```

4. Demo runtime blocks
```sh
docker exec b4b9e81a4d04 touch /evil
docker exec -u 0 b4b9e81a4d04 sh -c 'mount -t tmpfs none /mnt'
```

5. Short discussion of design decisions and trade-offs
AI code and diagram generation
Automation vs manual
Scuffed everything (docker configs, log forwarding, full automation, etc)
