#!/bin/bash
# Run by zz-fyi-apply.hook inside the ISO's root, after every package is
# installed: fyi's files go over the packages' (their configs replace sway's,
# nftables', ...), then the fyi user is made, and the stage is removed.
set -euo pipefail
stage=/var/lib/fyi-iso/stage
cp -a "$stage/." /
rm -rf /var/lib/fyi-iso
# The fyi user (etc/sysusers.d/fyi.conf) and its home, from /etc/skel.
systemd-sysusers
install -d -m 0700 -o fyi -g fyi /home/fyi
cp -dRT --update=none --preserve=mode,timestamps,links /etc/skel /home/fyi
chown -R fyi:fyi /home/fyi
# No password, and none that everyone knows: the account is locked, sudo asks
# for a password, and the welcome terminal has you choose one first
# (usr/local/lib/fyi/set-password).
usermod -p '!' fyi
install -d -m 755 /var/lib/fyi
echo fyi >/var/lib/fyi/choose-password
