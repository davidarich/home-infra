output "proxmox_nodes" {
  description = "Names of the nodes in the Proxmox VE cluster."
  value       = data.proxmox_virtual_environment_nodes.all.names
}

output "management_vms" {
  description = "Management VMs managed by OpenTofu: VM ID and IP."
  value = {
    for name, vm in local.management_vm_facts : name => {
      vm_id = vm.vm_id
      ipv4  = vm.ipv4
    }
  }
}

output "vms" {
  description = "Kubernetes cluster VMs managed by OpenTofu: VM ID, IP and roles."
  value = {
    for name, vm in local.vm_facts : name => {
      vm_id         = vm.vm_id
      ipv4          = vm.ipv4
      control_plane = vm.control_plane
      worker        = vm.worker
    }
  }
}
