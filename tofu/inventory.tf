# Writes the Ansible inventory for the VMs on every apply: cluster VMs in Kubespray's group layout,
# management VMs in the 'management' group. Removed again on destroy (or when no VMs are defined).
resource "local_file" "ansible_inventory" {
  count = length(local.all_vms) > 0 ? 1 : 0

  filename = "${path.module}/../ansible/inventory/tofu.yml"
  content = templatefile("${path.module}/templates/inventory.yml.tftpl", {
    hosts                = local.vm_facts
    management_hosts     = local.management_vm_facts
    clusters             = distinct([for vm in values(local.vm_facts) : vm.cluster])
    vm_user              = var.vm_user
    ssh_private_key_path = var.ssh_private_key_path
  })
  file_permission = "0644"

  depends_on = [proxmox_virtual_environment_vm.vm]
}
