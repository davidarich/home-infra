# Read-only lookup used to verify connectivity/credentials.
# Add resources here (or split into additional *.tf files) as the project grows.
data "proxmox_virtual_environment_nodes" "all" {}
