locals {
  iso_name = "debian-${var.debian_version}-amd64-netinst.iso"
}

source "proxmox-iso" "debian" {
  # Connection
  proxmox_url              = var.proxmox_url
  username                 = var.proxmox_username
  token                    = var.proxmox_token
  insecure_skip_tls_verify = var.proxmox_insecure_skip_tls_verify
  node                     = var.proxmox_node

  # Template
  vm_id                = var.vm_id
  vm_name              = var.template_name
  template_description = "Debian ${var.debian_version}, built by Packer on ${timestamp()}"

  # Installer ISO, downloaded into Proxmox storage by the node itself
  boot_iso {
    type             = "scsi"
    iso_url          = "${var.debian_mirror}/${local.iso_name}"
    iso_checksum     = "file:${var.debian_mirror}/SHA256SUMS"
    iso_storage_pool = var.iso_storage_pool
    iso_download_pve = true
    unmount          = true
  }

  # Hardware
  os              = "l26"
  bios            = "seabios"
  cpu_type        = "x86-64-v2-AES"
  cores           = var.cores
  memory          = var.memory
  scsi_controller = "virtio-scsi-single"
  qemu_agent      = true

  disks {
    type         = "scsi"
    disk_size    = var.disk_size
    storage_pool = var.storage_pool
    format       = "raw"
    io_thread    = true
    discard      = true
  }

  network_adapters {
    model  = "virtio"
    bridge = var.network_bridge
  }

  # Cloud-init drive attached to the template, consumed by clones
  cloud_init              = true
  cloud_init_storage_pool = var.storage_pool

  # Preseed served over HTTP from this machine
  http_content = {
    "/preseed.cfg" = templatefile("${path.root}/http/preseed.pkrtpl.cfg", {
      build_password = var.build_password
    })
  }
  http_port_min  = 8800
  http_port_max  = 8810
  http_interface = var.http_interface

  boot_wait = "10s"
  boot_command = [
    "<esc><wait>",
    "install auto=true priority=critical ",
    "url=http://{{ .HTTPIP }}:{{ .HTTPPort }}/preseed.cfg ",
    "hostname=debian domain=local ",
    "<enter>",
  ]

  # Build-time SSH
  ssh_username = "packer"
  ssh_password = var.build_password
  ssh_timeout  = "30m"
}

build {
  sources = ["source.proxmox-iso.debian"]

  provisioner "shell" {
    execute_command = "sudo -E sh -eux '{{ .Path }}'"
    scripts         = ["${path.root}/scripts/cleanup.sh"]
  }

  post-processor "manifest" {
    output     = "packer-manifest.json"
    strip_path = true
  }
}
