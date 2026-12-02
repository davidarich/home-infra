#!/bin/sh
# Generalise the VM before Packer converts it to a template.
# Runs as root via sudo; must stay the last provisioner (it revokes the build user's sudo).
set -eux

export DEBIAN_FRONTEND=noninteractive
apt-get -y autoremove --purge
apt-get clean
rm -rf /var/lib/apt/lists/*

# Let cloud-init run fresh on every clone
cloud-init clean --logs --seed

# Unique identity per clone (machine-id regenerated at boot, SSH host keys by cloud-init)
truncate -s 0 /etc/machine-id
rm -f /var/lib/dbus/machine-id
ln -s /etc/machine-id /var/lib/dbus/machine-id
rm -f /etc/ssh/ssh_host_*

# Network: cloud-init's /etc/network/interfaces.d/50-cloud-init must be the sole network config on
# clones (the installer's DHCP stanza for the build NIC must not linger). Do NOT define lo here:
# cloud-init's file defines lo with the dns-nameservers/dns-search options, and a second lo stanza
# makes ifupdown raise lo without them, leaving /etc/resolv.conf with no nameserver.
# Editing the file does not affect the running interface, so Packer's SSH session survives.
cat > /etc/network/interfaces <<'EOF'
# Network interfaces (including lo) are configured by cloud-init in /etc/network/interfaces.d/50-cloud-init.
source /etc/network/interfaces.d/*
EOF
rm -f /etc/network/interfaces.d/50-cloud-init

# DNS: resolvconf builds /etc/resolv.conf at boot from cloud-init's dns-nameservers.
# Make sure it is the managed symlink and drop the build's saved resolver state.
ln -sfn /run/resolvconf/resolv.conf /etc/resolv.conf
rm -f /etc/resolvconf/resolv.conf.d/original
rm -f /run/resolvconf/interface/* 2>/dev/null || true

# Lock down the temporary build user
passwd -l packer
rm -f /etc/sudoers.d/packer

# Trim logs and shell history
find /var/log -type f -exec truncate -s 0 {} +
rm -f /root/.bash_history /home/packer/.bash_history

sync
