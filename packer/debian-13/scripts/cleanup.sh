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

# Lock down the temporary build user
passwd -l packer
rm -f /etc/sudoers.d/packer

# Trim logs and shell history
find /var/log -type f -exec truncate -s 0 {} +
rm -f /root/.bash_history /home/packer/.bash_history

sync
