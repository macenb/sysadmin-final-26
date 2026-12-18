# ---------------------------------------------------------------------------
# Linux VMs (docker-host, registry, wazuh) cloned from the cloud-init template.
# Each gets a per-VM cloud-init user-data snippet rendered from cloud-init/*.yaml.
# ---------------------------------------------------------------------------

locals {
  cloud_init_files = {
    docker-host = "cloud-init/docker-host.yaml"
    registry    = "cloud-init/registry.yaml"
    wazuh       = "cloud-init/wazuh.yaml"
  }
}

resource "proxmox_virtual_environment_file" "user_data" {
  for_each     = var.linux_vms
  content_type = "snippets"
  datastore_id = var.snippet_datastore
  node_name    = each.value.node

  source_raw {
    data = templatefile("${path.module}/${local.cloud_init_files[each.key]}", {
      hostname   = each.key
      ci_user    = var.ci_user
      ssh_pubkey = var.ssh_public_key
    })
    file_name = "${each.key}-user-data.yaml"
  }
}

resource "proxmox_virtual_environment_vm" "linux" {
  for_each  = var.linux_vms
  name      = each.key
  node_name = each.value.node
  vm_id     = each.value.vmid

  agent { enabled = true }

  clone {
    vm_id = var.template_id
    full  = true
  }

  cpu {
    cores = each.value.cores
    type  = "x86-64-v2-AES"
  }

  memory {
    dedicated = each.value.memory
  }

  disk {
    datastore_id = var.datastore
    interface    = "scsi0"
    size         = each.value.disk
    discard      = "on"
  }

  network_device {
    bridge = var.bridge
    model  = "virtio"
  }

  initialization {
    datastore_id      = var.datastore
    user_data_file_id = proxmox_virtual_environment_file.user_data[each.key].id

    ip_config {
      ipv4 {
        address = each.value.address
        gateway = each.value.gateway
      }
    }
  }

  lifecycle {
    ignore_changes = [clone, initialization[0].user_data_file_id]
  }
}

# ---------------------------------------------------------------------------
# Windows Server 2022 (win-ca). Installed interactively from ISO, then
# configured per docs/windows-ca-and-logging.md. Terraform only builds the shell.
# ---------------------------------------------------------------------------

resource "proxmox_virtual_environment_vm" "win_ca" {
  name      = "win-ca"
  node_name = var.pve_node
  vm_id     = 140

  # Keep disabled until qemu-guest-agent is installed inside Windows. If enabled,
  # `terraform apply` blocks ~15m waiting for an agent that isn't running during
  # the interactive install. Flip to true and re-apply after setup if you want
  # Proxmox to track the VM's IP/clean-shutdown.
  agent { enabled = false }

  cpu {
    cores = 4
    type  = "x86-64-v2-AES"
  }

  memory {
    dedicated = 8192
  }

  disk {
    datastore_id = var.datastore
    interface    = "scsi0"
    size         = 80
    discard      = "on"
  }

  # The bpg provider allows only one cdrom block. Boot from the Windows ISO.
  # The VirtIO driver ISO (var.virtio_iso) is mounted manually during the
  # interactive install so Setup can load the vioscsi/NetKVM drivers:
  #   qm set 140 --ide1 media=cdrom,file=${var.virtio_iso}
  # then swap back / eject after install. See docs/windows-ca-and-logging.md.
  cdrom {
    file_id   = var.windows_iso
    interface = "ide0"
  }

  network_device {
    bridge = var.bridge
    model  = "virtio"
  }

  operating_system {
    type = "win11" # WS2022 uses the win11/win10 machine profile
  }

  lifecycle {
    ignore_changes = [cdrom]
  }
}

output "linux_vm_ips" {
  value = { for k, v in var.linux_vms : k => v.address }
}

# Surfaces the VirtIO ISO path for the manual mount step during Windows install.
output "virtio_iso_for_windows_install" {
  value = var.virtio_iso
}
