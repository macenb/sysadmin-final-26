# Ansible

These ansible playbooks do the setup, configuration, and hardening on the Linux machines (Wazuh, Docker, and the Registry).

### Prerequisites

- Populate a password into ./secrets.yml following the template [./secrets.example.yml](./secrets.example.yml)
- It should be installed by ansible already, but just check that requirements.yml are all installed

### Usage

Nice and easy:
```sh
ansible-playbook -i inventory.ini site.yml -e @secrets.yml
```

There are further subdivisions you can access with like `--tags` and `--limit` but I don't have those documented. I think `wazuh` is one?