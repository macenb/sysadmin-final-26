# Cosign keys

Generate these here and they get used by ansible to set up cosign. The following command will ask for a password and you'll use the one in `.env` (`COSIGN_PASSWORD`). It will generate the `cosign.key` and `cosign.pub` files. 

```bash
cosign generate-key-pair
```

Ansible is set up to auto-redistribute if you ever rotate keys, bc I did so during testing several times and had to fix the ansible