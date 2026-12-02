locals {
  # Kubernetes cluster VMs (var.vms), with derived facts shared by the VMs and the generated inventory.
  vm_facts = {
    for name, vm in var.vms : name => merge(vm, {
      ipv4    = "${var.ipv4_network_prefix}.${vm.vm_id}"
      cluster = regex("^k8s-(c[0-9]{2})-", name)[0] # "c01"
    })
  }

  # Management VMs (var.management_vms) - not part of any cluster.
  management_vm_facts = {
    for name, vm in var.management_vms : name => merge(vm, {
      ipv4 = "${var.ipv4_network_prefix}.${vm.vm_id}"
    })
  }

  # Every VM, normalised to the attributes the VM resource needs. Keyed by hostname, so cluster VMs
  # keep their existing resource addresses (proxmox_virtual_environment_vm.vm["k8s-c01-n01"], ...).
  all_vms = merge(
    {
      for name, vm in local.vm_facts : name => {
        vm_id   = vm.vm_id
        ipv4    = vm.ipv4
        cores   = vm.cores
        memory  = vm.memory
        disk_gb = vm.disk_gb
        tags = compact([
          "k8s-${vm.cluster}",
          vm.control_plane ? "control-plane" : "",
          vm.worker ? "worker" : "",
        ])
      }
    },
    {
      for name, vm in local.management_vm_facts : name => {
        vm_id   = vm.vm_id
        ipv4    = vm.ipv4
        cores   = vm.cores
        memory  = vm.memory
        disk_gb = vm.disk_gb
        tags    = ["management"]
      }
    },
  )
}

# VMs cloned from the Packer-built Debian 13 template. Settings that differ from the
# provider's defaults are pinned to match the template (CPU type, SCSI controller, ...).
resource "proxmox_virtual_environment_vm" "vm" {
  for_each = local.all_vms

  name      = each.key # also becomes the hostname via cloud-init
  node_name = var.proxmox_node
  vm_id     = each.value.vm_id
  tags      = sort(concat(["tofu"], each.value.tags))

  on_boot         = true
  stop_on_destroy = true

  clone {
    vm_id = var.template_vm_id
    full  = true
  }

  agent {
    enabled = true
  }

  operating_system {
    type = "l26"
  }

  cpu {
    cores = each.value.cores
    type  = "x86-64-v2-AES"
  }

  memory {
    dedicated = each.value.memory
  }

  scsi_hardware = "virtio-scsi-single"

  # Grows the template's 10G disk; cloud-init expands the root partition on first boot.
  disk {
    interface    = "scsi0"
    datastore_id = var.datastore
    size         = each.value.disk_gb
    file_format  = "raw"
    iothread     = true
    discard      = "on"
  }

  network_device {
    bridge = var.network_bridge
    model  = "virtio"
  }

  initialization {
    # Reuse the template's cloud-init drive (ide0) instead of adding a second one.
    interface    = "ide0"
    datastore_id = var.datastore

    ip_config {
      ipv4 {
        address = "${each.value.ipv4}/${var.ipv4_prefix_length}"
        gateway = var.ipv4_gateway
      }
    }

    dns {
      domain  = var.dns_domain
      servers = var.dns_servers
    }

    user_account {
      username = var.vm_user
      keys     = [trimspace(file("${path.module}/${var.ssh_public_key_file}"))]
    }
  }
}
