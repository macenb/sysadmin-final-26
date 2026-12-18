### Cosign
This isn't setup, this is the actual tests and demos and stuff. The ansible places all of these files on the system so you just have to go and run the commands.

First, on registry, you have to build, sign, and push the image for the project as well as its dependencies (i.e. caddy and postgres).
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

