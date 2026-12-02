terraform {
  required_version = ">= 1.13.0"

  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.124.0"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
  }

  # State is stored locally (terraform.tfstate) by default.
  # Configure a remote backend here when ready, e.g.:
  # backend "s3" {}
}
