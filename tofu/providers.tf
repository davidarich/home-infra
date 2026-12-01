# Any argument left null falls back to the provider's environment variables:
#   PROXMOX_VE_ENDPOINT, PROXMOX_VE_API_TOKEN, PROXMOX_VE_INSECURE,
#   PROXMOX_VE_SSH_USERNAME, PROXMOX_VE_SSH_PRIVATE_KEY, ...
provider "proxmox" {
  endpoint  = var.proxmox_endpoint
  api_token = var.proxmox_api_token
  insecure  = var.proxmox_insecure

  # Some operations (e.g. uploading snippets/files, certain disk imports)
  # require SSH access to the node. Uncomment when needed.
  # ssh {
  #   agent    = true
  #   username = "root"
  # }
}
