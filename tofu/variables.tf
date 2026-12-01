variable "proxmox_endpoint" {
  description = "Proxmox VE API endpoint, e.g. https://pve.example.lan:8006/"
  type        = string
  default     = null
}

variable "proxmox_api_token" {
  description = "Proxmox VE API token in the form 'user@realm!tokenid=secret'."
  type        = string
  default     = null
  sensitive   = true
}

variable "proxmox_insecure" {
  description = "Skip TLS verification (e.g. for self-signed certificates)."
  type        = bool
  default     = null
}
