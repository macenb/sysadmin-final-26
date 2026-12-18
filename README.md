# Final Project

### Diagram

![Diagram](./docs/architecture-diagram.png)

### AI Notice

I used AI for code generation and generating the architecture diagram above (it used mermaid for that so the mermaid text file pre-generation is also stored in docs). I used the OMP coding agent and Claude Opus in conjunction with a local instance of Ternary Bonsai 27B to complete all AI tasks.

I did not use AI for any of this documentation, the video, or any of the steps executed manually in SSH. I also ran ansible and terraform myself, AI did not do that. I had to make frequent edits and corrections to the AI generation of code for this lab as well.

### Documentation Index

There are several main documentation points. First, the video demo is stored on [YouTube](https://youtu.be/VYwa6OMwrFE) for your viewing pleasure. Within this repo, there are several docs locations:
- This file has deploy information and links to info about IAC, Cosign, etc
- This file also has the architecture diagram
- An AI-generated CIS compliance matrix lives [here](./docs/cis-docker-compliance-matrix.md). I reviewed it and thought about rewriting it in my own words, but I felt like its output was sufficient for the task at hand and left it at that
- The [benchmark results](./docs/docker-bench-after.txt) also live in the docs folder, though just the "after" ones because i didn't want to bother installing docker and running the benchmark on a bare host without images... that seemed pretty redundant so dock me points if you must
- I also have my [video notes](./docs/video.md) here, too, if you wanna look through them lol. Much of that is repeat from this document I just wanted it in concise format to support the necessary speed of the video
- I also have my [lessons learned](./docs/lessons-learned.md)
- I also have the [original proposal](./docs/final_project.pdf)
- All of the Docker code for my docker containers is in [./stack](./stack/)

### Deploy

This deploy happens in multiple steps: terraform -> CA -> ansible -> idk

[Terraform](./iac/terraform/README.md) is in charge of infrastructure provisioning, since it works so well for that specifically. It provisions the four boxes with cloud-init and then leaves them for configuration. See its readme linked before for use.

Windows server has interactive install, so that install process happens and then the certs are provisioned.

<details>
<summary>Windows Provisioning</summary>

First, the drivers need to be installed, so mount the virtio driver with:
```sh
qm set 140 --ide1 media=cdrom,file=local:iso/virtio-win.iso
```

Then, you find that mount in Windows (needs restart before it shows up):
```powershell
Get-CimInstance Win32_CDROMDrive | Select-Object Drive, VolumeName
msiexec /i D:\virtio-win-gt-x64.msi /qn /norestart
```
The drivers also need to be installed during installer to let it show the disc, but it only installs the necessary drivers for the iscsi. The NIC is the main reason you install these drivers post-install, but it also installs qemu-guest-agent.

To actually set the network address, you need to run the following. I also turned off DHCP for the interface, but I don't think that's necessary?

```
New-NetIPAddress -InterfaceAlias "Ethernet" -IPAddress 172.19.5.30 -PrefixLength 24 -DefaultGateway
172.19.5.1
Set-DnsClientServerAddress -InterfaceAlias "Ethernet" -ServerAddresses 172.19.5.1
Test-NetConnection 172.19.5.2 # ping
```

For the next step, you need to populate the hosts file, too:
```ps1
Add-Content C:\Windows\System32\drivers\etc\hosts "172.19.5.11`tregistry.lab.local"
type C:\Windows\System32\drivers\etc\hosts
Add-Content C:\Windows\System32\drivers\etc\hosts "172.19.5.10`tproxy.lab.local"
Add-Content C:\Windows\System32\drivers\etc\hosts "172.19.5.20`twazuh.lab.local"
Add-Content C:\Windows\System32\drivers\etc\hosts "172.19.5.30`tca.lab.local"
```

Also to install and enable ssh:
```ps1
Add-WindowsCapability -Online -Name OpenSSH.Server~~~~0.0.1.0
Start-Service sshd
New-NetFirewallRule -Name sshd -DisplayName 'OpenSSH Server' -Enabled True -Direction Inbound -Protocol TCP -Action Allow -LocalPort 22

# if you want it to auto-start (idc about this bc i just did it in one shot)
Set-Service sshd -StartupType Automatic
```
</details>

<details>
<summary>CA Deploy</summary>
First, it expects the following hostnames (formatted for `/etc/hosts`):
```
172.19.5.10  proxy.lab.local docker-host
172.19.5.11  registry.lab.local registry
172.19.5.20  wazuh.lab.local wazuh
172.19.5.30  ca.lab.local win-ca
```

Then, on windows, install the CA service and set everything up:
```ps1
Install-WindowsFeature AD-Certificate -IncludeManagementTools
Install-AdcsCertificationAuthority -CAType StandaloneRootCA -CACommonName "Final Root CA" -KeyLength 4096 -HashAlgorithmName SHA256 -ValidityPeriod Years -ValidityPeriodUnits 5
```

Once the CA has been created, you just have to deploy certs. I pushed out 2 for this lab from the CA: one for the Caddy proxy and one for the registry. I also copied the root CA cert and added it to all the hosts in the next ansible step so that requests to the docker registry would be supported without the insecure message.

On the host for the cert (docker for proxy, and registry for registry), run the following command to request a cert, subbing the right CN/altname and IP to do the proxy box.
```sh
openssl req -new -newkey rsa:2048 -nodes -keyout registry.key -out registry.csr -subj "/CN=registry.lab.local" -addext "subjectAltName=DNS:registry.lab.local,IP:172.19.5.11"
```
Then for each on Windows, submit the request and do the signing:
```powershell
hostname # get $hostname
certutil -getreg CA\CommonName # get $ca-name
# use these to populate the fields below

certreq -submit -config "hostname\ca-name" .\registry.csr registry.cer
certreq -resubmit 2 #request id - propagate this to the next command
certreq -retrieve -config "hostname\ca-name" 2 registry.cer
# for the above command it was hanging on trying to replace the .rsp file so i moved that to .\bak
```

Once the certs are created, gather them to the local host with `scp` or something similar and place them in the following locations:
- `iac/ansible/roles/docker_host/files/rootca.crt` (root CA from Windows)
- `iac/ansible/roles/registry/files/rootca.crt` (root CA from Windows)
- `iac/ansible/roles/registry/files/registry.crt` (final cert `.cer` from Windows)
- `iac/ansible/roles/registry/files/registry.key` (original key from registry host)
- `stack/secrets/proxy.crt` (final cert `.cer` from Windows)
- `stack/secrets/proxy.key` (original key from docker host)

</details>

<details>
<summary>Cosign Setup</summary>
Generate the cosign keypair locally, which means you install cosign and then in `pipeline/cosign` run `cosign generate-key-pair`. It will prompt for a password, and you should use the same password stored in `pipeline/cosign/.env`.
</details>

Once cosign and certficates are set up and stored locally, you can run the Ansible scripts that do configuration and hardening in `iac/ansible`. There is a [Ansible README](./iac/ansible/README.md) describing that process

<details>
<summary></summary>
</details>

### Cosign

All of the cosign stuff and image deployment is a part of the deploy pipeline documented in [the pipeline directory](./pipeline/README.md)

### Wazuh
Wazuh sets up due to the image being pulled by terraform instantly. However, the forwarder on windows needs to be installed, so these are docs for that. Firstly, to find the password for the web gui, run:
```sh
sudo tar -O -xf /wazuh-install-files.tar wazuh-install-files/wazuh-passwords.txt
```

This will print all the passwords auto-generated and the first should be to the web console. Once you're there, you can go to the endpoints window and just use the commands for Deploy New Agent to get windows connected and online

For Linux forwarders, all of that is configured through ansible.