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

# --- VM placement ------------------------------------------------------------

variable "proxmox_node" {
  description = "Proxmox node the VMs are created on."
  type        = string
  default     = "vhost01"
}

variable "template_vm_id" {
  description = "VM ID of the Packer-built template to clone (packer/debian-13)."
  type        = number
  default     = 9000
}

variable "datastore" {
  description = "Datastore for VM disks and the cloud-init drive."
  type        = string
  default     = "local-lvm"
}

variable "network_bridge" {
  description = "Bridge the VMs are attached to."
  type        = string
  default     = "vmbr0"
}

# --- VM network --------------------------------------------------------------

variable "ipv4_network_prefix" {
  description = "First three octets of the VM network. A VM's IP is <prefix>.<vm_id>."
  type        = string
  default     = "192.168.1"
}

variable "ipv4_prefix_length" {
  description = "Subnet prefix length of the VM network."
  type        = number
  default     = 24
}

variable "ipv4_gateway" {
  description = "Default gateway for the VMs."
  type        = string
  default     = "192.168.1.1"
}

variable "dns_servers" {
  description = "DNS servers configured on the VMs."
  type        = list(string)
  default     = ["192.168.1.1"]
}

variable "dns_domain" {
  description = "DNS search domain configured on the VMs."
  type        = string
  default     = "richnet.local"
}

# --- VM access ---------------------------------------------------------------

variable "vm_user" {
  description = "Login user created by cloud-init (passwordless sudo, SSH key only)."
  type        = string
  default     = "ansible"
}

variable "ssh_public_key_file" {
  description = "Public key installed for vm_user, relative to tofu/."
  type        = string
  default     = "../keys/ansible_ed25519.pub"
}

variable "ssh_private_key_path" {
  description = "Path to the matching private key as seen by Ansible (written into the generated inventory)."
  type        = string
  default     = "~/.ssh/ansible_ed25519"
}

# --- VMs ---------------------------------------------------------------------

variable "vms" {
  description = <<-EOT
    VMs to create, keyed by hostname (k8s-cNN-nNN: cluster NN, node NN).
    The IP is derived from the VM ID: <ipv4_network_prefix>.<vm_id>.
  EOT
  type = map(object({
    vm_id         = number
    control_plane = optional(bool, false) # also joins etcd
    worker        = optional(bool, true)
    cores         = optional(number, 2)
    memory        = optional(number, 4096) # MiB
    disk_gb       = optional(number, 40)
  }))
  default = {}

  validation {
    condition     = alltrue([for name, _ in var.vms : can(regex("^k8s-c[0-9]{2}-n[0-9]{2}$", name))])
    error_message = "VM names must look like k8s-c01-n01 (cluster 01, node 01)."
  }

  validation {
    # See the network table in README.md: .205-.209 is the k8s-c01 MetalLB pool, .210-.249 is unassigned.
    condition     = alltrue([for vm in values(var.vms) : vm.vm_id >= 201 && vm.vm_id <= 204])
    error_message = "vm_id must be between 201 and 204 (it is also the last octet of the VM's IP). 192.168.1.205-209 is the k8s-c01 MetalLB pool; 210-249 are unassigned - widen this range deliberately when allocating them."
  }

  validation {
    condition     = length(distinct([for vm in values(var.vms) : vm.vm_id])) == length(var.vms)
    error_message = "Each VM needs a unique vm_id."
  }

  validation {
    condition     = alltrue([for vm in values(var.vms) : vm.control_plane || vm.worker])
    error_message = "Each VM must be a control plane node, a worker, or both."
  }
}

variable "management_vms" {
  description = <<-EOT
    Management VMs that are not part of any Kubernetes cluster (e.g. a jumpbox), keyed by hostname.
    Same template, user and SSH key as the cluster VMs. The IP is derived from the VM ID:
    <ipv4_network_prefix>.<vm_id>.
  EOT
  type = map(object({
    vm_id   = number
    cores   = optional(number, 2)
    memory  = optional(number, 2048) # MiB
    disk_gb = optional(number, 20)
  }))
  default = {}

  validation {
    condition = alltrue([
      for name, _ in var.management_vms :
      can(regex("^[a-z0-9]([a-z0-9-]*[a-z0-9])?$", name)) && !startswith(name, "k8s-")
    ])
    error_message = "Management VM names must be lowercase hostnames (a-z, 0-9, -) and must not start with k8s- (that prefix is for cluster VMs in var.vms)."
  }

  validation {
    # See the network table in README.md. Only allocated addresses are allowed.
    condition     = alltrue([for vm in values(var.management_vms) : contains([199], vm.vm_id)])
    error_message = "Management vm_id must be 199 (it is also the last octet of the VM's IP). Allocate more addresses in the README network table first, then extend this list."
  }

  validation {
    condition     = length(distinct([for vm in values(var.management_vms) : vm.vm_id])) == length(var.management_vms)
    error_message = "Each management VM needs a unique vm_id."
  }
}
