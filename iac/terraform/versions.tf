terraform {
  required_version = ">= 1.6.0"

  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = ">= 0.60.0"
    }
  }
}

provider "proxmox" {
  endpoint  = var.pve_endpoint # e.g. https://172.19.5.2:8006/
  api_token = var.pve_api_token
  insecure  = var.pve_insecure # true until the PVE cert is CA-signed

  ssh {
    agent    = true
    username = "root"
    # Pin each node's SSH address. Without this, the provider asks the Proxmox
    # API for the node IP and may get an unreachable management address (e.g. a
    # 10.x interface) for snippet upload / disk import. One block per node that
    # hosts VMs (pve-1 for most, pve-2 for wazuh).
    dynamic "node" {
      for_each = var.pve_node_addresses
      content {
        name    = node.key
        address = node.value
      }
    }
  }
}
