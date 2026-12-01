# home-infra

Infrastructure-as-code (IaC) for my home lab running on Proxmox.

## Tools

- **`packer/`** – [Packer](https://developer.hashicorp.com/packer) templates that build OS VM templates on Proxmox VE
  from installer ISOs, using the [`hashicorp/proxmox`](https://developer.hashicorp.com/packer/integrations/hashicorp/proxmox)
  plugin.
- **`tofu/`** – [OpenTofu](https://opentofu.org/) open source Terraform alternative for configuration that provisions infrastructure on Proxmox VE using the
  [`bpg/proxmox`](https://search.opentofu.org/provider/bpg/proxmox/latest) provider.
- **`ansible/`** – [Ansible](https://docs.ansible.com/) configuration that configures hosts after they exist.

## Layout

```
home-infra/
├── tofu/
│   ├── versions.tf               # OpenTofu & provider version constraints, backend
│   ├── providers.tf              # Proxmox provider configuration
│   ├── variables.tf              # Input variables
│   ├── main.tf                   # Resources and data sources
│   ├── outputs.tf                # Outputs
│   └── terraform.tfvars.example  # Example variable values
├── packer/
│   ├── proxmox.pkrvars.hcl.example  # Shared connection values for all OS builds
│   └── debian-13/                   # One self-contained folder per OS
│       ├── config.pkr.hcl           # Packer & plugin version constraints
│       ├── variables.pkr.hcl        # Input variables
│       ├── debian.pkr.hcl           # proxmox-iso source + build
│       ├── http/preseed.pkrtpl.cfg  # Debian installer answers (templated)
│       └── scripts/cleanup.sh       # Generalises the VM before templating
└── ansible/
    ├── ansible.cfg               # Ansible settings (picked up when run from ansible/)
    ├── requirements.yml          # Galaxy collections/roles
    ├── inventory/
    │   ├── hosts.yml             # Static inventory
    │   └── group_vars/all.yml    # Variables for all hosts
    ├── playbooks/
    │   └── site.yml              # Entry-point playbook
    └── roles/                    # Local roles
```

## Requirements

- [OpenTofu](https://opentofu.org/docs/intro/install/) >= 1.13
- [Packer](https://developer.hashicorp.com/packer/install) >= 1.11
- [Ansible](https://docs.ansible.com/ansible/latest/installation_guide/) (on Windows, run it from WSL – Ansible does not
  support Windows as a control node)
- A Proxmox VE API token
- Network access from your machine to the Proxmox API (port 8006), and from build VMs back to your machine (Packer)

## Platform setup

Each tool can run from Windows or Linux:

| Tool     | Windows             | Linux  |
| -------- | ------------------- | ------ |
| OpenTofu | Native (PowerShell) | Native |
| Packer   | Native (PowerShell) | Native |
| Ansible  | WSL only            | Native |

### Windows

Install OpenTofu and Packer natively, using either winget or Chocolatey:

```powershell
winget install --id OpenTofu.Tofu
winget install --id Hashicorp.Packer
# or
choco install opentofu packer
```

Open a new terminal afterwards so `tofu` and `packer` are on `PATH`.

Install Ansible inside WSL (Ubuntu or Debian):

```powershell
wsl --install -d Ubuntu   # once, if WSL is not set up yet
```

```sh
# inside WSL
sudo apt update && sudo apt install -y pipx
pipx ensurepath
pipx install --include-deps ansible
```

Windows-specific notes:

- **Line endings:** `.gitattributes` keeps shell scripts and preseed files as LF even with `core.autocrlf=true`. Don't
  convert them to CRLF in your editor, or they will fail inside the Linux guests.
- **Running Ansible against the Windows checkout:** WSL mounts `C:\` at `/mnt/c` as world-writable, and Ansible
  **ignores `ansible.cfg` in a world-writable directory**. Either point it at the file explicitly:

  ```sh
  cd /mnt/c/Projects/home-infra/ansible
  export ANSIBLE_CONFIG=$PWD/ansible.cfg
  ```

  or clone the repo a second time inside the WSL filesystem (e.g. `~/home-infra`) and run Ansible from there.

- **SSH keys in WSL:** keys copied from Windows need `chmod 600 ~/.ssh/id_*`, or SSH refuses to use them. Keep them under
  `~/.ssh` in WSL rather than using `/mnt/c/Users/...`.
- **Run Packer from PowerShell, not WSL.** With WSL's default NAT networking, build VMs cannot reach Packer's HTTP
  server inside WSL, so the Debian installer cannot fetch its preseed.
- **Firewall:** allow inbound TCP 8800–8810 so build VMs can reach Packer (run once in an elevated PowerShell):

  ```powershell
  New-NetFirewallRule -DisplayName "Packer HTTP" -Direction Inbound -Protocol TCP -LocalPort 8800-8810 -Action Allow -Profile Private
  ```

### Linux

On Debian or Ubuntu:

```sh
# OpenTofu (official installer script, sets up the apt repo)
curl -fsSL https://get.opentofu.org/install-opentofu.sh -o install-opentofu.sh
chmod +x install-opentofu.sh && ./install-opentofu.sh --install-method deb && rm install-opentofu.sh

# Packer (HashiCorp apt repo)
wget -O- https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(lsb_release -cs) main" \
  | sudo tee /etc/apt/sources.list.d/hashicorp.list
sudo apt update && sudo apt install -y packer

# Ansible
sudo apt install -y pipx
pipx ensurepath
pipx install --include-deps ansible
```

For other distributions, see each tool's install page linked under [Requirements](#requirements).

If a host firewall is running, allow the Packer HTTP ports:

```sh
sudo ufw allow 8800:8810/tcp          # ufw
sudo firewall-cmd --add-port=8800-8810/tcp   # firewalld (add --permanent to persist)
```

### Environment variables

The sections below show variables in both shells. PowerShell `$env:` variables, like bash `export`s, only last for the
current session. Using the git-ignored `*.tfvars` / `*.pkrvars.hcl` files avoids re-entering them.

## OpenTofu

### Proxmox API token

On a Proxmox node, create a user, role binding and token (adjust privileges to taste):

```sh
pveum user add terraform@pve
pveum aclmod / -user terraform@pve -role Administrator
pveum user token add terraform@pve provider --privsep=0
```

The token is used in the form `terraform@pve!provider=<secret>`.

### Configuration

Either copy `tofu/terraform.tfvars.example` to `tofu/terraform.tfvars` and fill it in, or set environment variables:

```powershell
# Windows (PowerShell)
Copy-Item tofu\terraform.tfvars.example tofu\terraform.tfvars   # or use env vars:
$env:PROXMOX_VE_ENDPOINT  = "https://pve.example.lan:8006/"
$env:PROXMOX_VE_API_TOKEN = "terraform@pve!provider=<secret>"
$env:PROXMOX_VE_INSECURE  = "true"
```

```sh
# Linux (bash)
cp tofu/terraform.tfvars.example tofu/terraform.tfvars   # or use env vars:
export PROXMOX_VE_ENDPOINT="https://pve.example.lan:8006/"
export PROXMOX_VE_API_TOKEN='terraform@pve!provider=<secret>'   # single quotes: '!' is special in bash
export PROXMOX_VE_INSECURE=true
```

### Usage

Run from inside `tofu/`, or from the repo root with `-chdir` (same commands in PowerShell and bash):

```sh
tofu -chdir=tofu init
tofu -chdir=tofu plan
tofu -chdir=tofu apply
```

A successful `apply` outputs `proxmox_nodes`, confirming the connection works.

State (`terraform.tfstate`) and the `.terraform/` directory are created inside `tofu/` and are git-ignored.
Commit `tofu/.terraform.lock.hcl`.

## Packer

Each folder under `packer/` builds one OS into a Proxmox VM template. Templates use VM IDs from **9000** upward
(`debian-13` → 9000). The node downloads the installer ISO into `iso_storage_pool` and checks it against the
distribution's `SHA256SUMS`.

### Configuration

Copy `packer/proxmox.pkrvars.hcl.example` to `packer/proxmox.pkrvars.hcl` and fill it in, or set environment variables.
Unlike OpenTofu, the token is split into ID and secret, and the URL includes `/api2/json`:

```powershell
# Windows (PowerShell)
Copy-Item packer\proxmox.pkrvars.hcl.example packer\proxmox.pkrvars.hcl   # or use env vars:
$env:PROXMOX_URL      = "https://pve.example.lan:8006/api2/json"
$env:PROXMOX_USERNAME = "terraform@pve!provider"
$env:PROXMOX_TOKEN    = "<secret>"
```

```sh
# Linux (bash)
cp packer/proxmox.pkrvars.hcl.example packer/proxmox.pkrvars.hcl   # or use env vars:
export PROXMOX_URL="https://pve.example.lan:8006/api2/json"
export PROXMOX_USERNAME='terraform@pve!provider'
export PROXMOX_TOKEN='<secret>'
```

The same API token used by OpenTofu works.

### Usage

Run from inside the OS folder (same commands in PowerShell and bash):

```sh
cd packer/debian-13
packer init .
packer validate -var-file ../proxmox.pkrvars.hcl .
packer build    -var-file ../proxmox.pkrvars.hcl .
```

Keep a space between `-var-file` and the path. Windows PowerShell 5.1 splits an unquoted argument like
`-var-file=../proxmox.pkrvars.hcl` at the `.`, so Packer just prints its usage text. Quoting the whole argument
(`"-var-file=../proxmox.pkrvars.hcl"`) also works.

If you use env vars instead of the vars file, leave out `-var-file ...` and pass the build password directly, e.g.
`-var build_password=...`, or set `PKR_VAR_build_password`. It has no default.

Notes:

- **Firewall:** the build VM fetches `preseed.cfg` from an HTTP server Packer runs on your machine (ports 8800–8810).
  Open those ports as described in [Platform setup](#platform-setup).
- **Wrong IP advertised:** without `http_interface`, the Proxmox plugin advertises the *first* IPv4 address it finds.
  On machines with several adapters (a disconnected NIC with a `169.254.x.x` address, WSL/Hyper-V/VPN adapters,
  Docker or libvirt bridges) that may be one the VM can't reach. The symptom is the installer stuck on a blue screen,
  with its log (Alt+F4 in the console) ending at `Menu item 'network-preseed' selected`, while Packer keeps
  waiting for SSH. Set `http_interface` in `proxmox.pkrvars.hcl`, e.g. `"Ethernet"` (Windows, see `Get-NetAdapter`) or
  `"eth0"` (Linux).
- **Rebuilding:** the build fails if VM ID 9000 already exists. Delete the old template first (or build with
  `-var vm_id=...`).
- **Debian point releases:** when a new one ships, the pinned ISO moves to the archive. Bump `debian_version`.
- The build VM needs DHCP and internet access on `network_bridge`.

## Ansible

Run Ansible from inside `ansible/` so that `ansible.cfg` is picked up. On Windows, run these commands in WSL (see the
`ansible.cfg` note in [Windows setup](#windows)):

```sh
cd ansible
ansible-galaxy install -r requirements.yml   # once, or when requirements change
ansible-playbook playbooks/site.yml
```

Add hosts to `inventory/hosts.yml`. Secrets should be encrypted with `ansible-vault`; vault password files
(`.vault_pass*`) are git-ignored.
