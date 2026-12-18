variable "pve_endpoint" {
  type        = string
  description = "Proxmox API endpoint, e.g. https://172.19.5.2:8006/"
}

variable "pve_api_token" {
  type        = string
  sensitive   = true
  description = "root@pam!terraform=<uuid> token value"
}

variable "pve_insecure" {
  type        = bool
  default     = true
  description = "Skip TLS verify on the PVE API (true until PVE has a CA cert)"
}

variable "pve_node" {
  type        = string
  default     = "pve"
  description = "Target Proxmox node name"
}

variable "pve_node_addresses" {
  type        = map(string)
  description = "Proxmox node name -> reachable SSH address, for snippet upload / disk import. One entry per node that hosts VMs."
  default     = { "pve-1" = "172.19.5.2" }
}

variable "datastore" {
  type        = string
  default     = "labstorage"
  description = "Shared storage for VM disks + the cloud-init drive. Ceph RBD 'labstorage' (content type 'images'); lets VMs migrate across nodes."
}

variable "snippet_datastore" {
  type        = string
  default     = "local"
  description = "Storage holding the cloud-init user-data SNIPPET. Must support content type 'snippets' — RBD/LVM CANNOT; use a dir (local) or CephFS. Node-local 'local' is fine since VMs are created on pve_node."
}

variable "template_id" {
  type        = number
  default     = 9001
  description = "VMID of the ubuntu-2204-cloudinit template"
}

variable "bridge" {
  type        = string
  default     = "vmbr0"
  description = "Proxmox bridge for all VMs (flat network, no VLAN tagging)"
}

variable "ci_user" {
  type    = string
  default = "ubuntu"
}

variable "ssh_public_key" {
  type        = string
  description = "SSH public key injected into all Linux VMs"
}

variable "windows_iso" {
  type        = string
  default     = "local:iso/windows-server-2022.iso"
  description = "Proxmox path to the WS2022 ISO"
}

variable "virtio_iso" {
  type        = string
  default     = "local:iso/virtio-win.iso"
  description = "VirtIO drivers ISO for the Windows install"
}

# Per-VM spec: address and resources. Flat network — one subnet, no VLANs.
variable "linux_vms" {
  type = map(object({
    vmid    = number
    node    = string # Proxmox node to place this VM on
    address = string # CIDR, e.g. 172.19.5.10/24
    gateway = string
    cores   = number
    memory  = number
    disk    = number # GiB
  }))
  default = {
    docker-host = { vmid = 110, node = "pve-1", address = "172.19.5.10/24", gateway = "172.19.5.1", cores = 4, memory = 8192, disk = 60 }
    registry    = { vmid = 120, node = "pve-1", address = "172.19.5.11/24", gateway = "172.19.5.1", cores = 2, memory = 4096, disk = 40 }
    wazuh       = { vmid = 130, node = "pve-2", address = "172.19.5.20/24", gateway = "172.19.5.1", cores = 4, memory = 12288, disk = 80 }
  }
}
