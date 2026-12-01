# --- Proxmox connection ----------------------------------------------------
# Any value left null falls back to the plugin's environment variables:
#   PROXMOX_URL, PROXMOX_USERNAME, PROXMOX_TOKEN

variable "proxmox_url" {
  description = "Proxmox VE API URL, including /api2/json, e.g. https://pve.example.lan:8006/api2/json"
  type        = string
  default     = null
}

variable "proxmox_username" {
  description = "API token ID in the form 'user@realm!tokenid' (without the secret)."
  type        = string
  default     = null
}

variable "proxmox_token" {
  description = "API token secret (the UUID part only)."
  type        = string
  default     = null
  sensitive   = true
}

variable "proxmox_insecure_skip_tls_verify" {
  description = "Skip TLS verification (e.g. for self-signed certificates)."
  type        = bool
  default     = false
}

# --- Placement ---------------------------------------------------------------

variable "proxmox_node" {
  description = "Proxmox node to build on."
  type        = string
  default     = "pve"
}

variable "storage_pool" {
  description = "Storage pool for the VM disk and cloud-init drive."
  type        = string
  default     = "local-lvm"
}

variable "iso_storage_pool" {
  description = "Storage pool the installer ISO is downloaded to (must allow 'ISO image' content)."
  type        = string
  default     = "local"
}

variable "network_bridge" {
  description = "Bridge the build VM is attached to (needs DHCP and internet access)."
  type        = string
  default     = "vmbr0"
}

# --- VM / template -----------------------------------------------------------

variable "vm_id" {
  description = "VM ID of the resulting template. Templates live at 9000+."
  type        = number
  default     = 9000
}

variable "template_name" {
  description = "Name of the resulting template."
  type        = string
  default     = "debian-13-template"
}

variable "cores" {
  type    = number
  default = 2
}

variable "memory" {
  description = "Memory in MiB."
  type        = number
  default     = 2048
}

variable "disk_size" {
  description = "Template disk size. Clones can grow it; cloud-init expands the root partition."
  type        = string
  default     = "10G"
}

# --- Debian ------------------------------------------------------------------

variable "debian_version" {
  description = "Debian point release. When a newer one ships, the old ISO moves to cdimage.debian.org/cdimage/archive/ – bump this."
  type        = string
  default     = "13.8.0"
}

variable "debian_mirror" {
  description = "Base URL of the netinst ISO directory."
  type        = string
  default     = "https://cdimage.debian.org/debian-cd/current/amd64/iso-cd"
}

# --- Build-time access -------------------------------------------------------

variable "build_password" {
  description = "Password of the temporary 'packer' user used for SSH during the build. Locked before templating."
  type        = string
  default     = "packer"
  sensitive   = true
}

variable "http_interface" {
  description = "Host network interface to serve preseed.cfg on. Set it if Packer picks the wrong one (e.g. a WSL/Hyper-V adapter)."
  type        = string
  default     = null
}
