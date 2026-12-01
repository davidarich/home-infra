output "proxmox_nodes" {
  description = "Names of the nodes in the Proxmox VE cluster."
  value       = data.proxmox_virtual_environment_nodes.all.names
}
