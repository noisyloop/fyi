#!/usr/bin/env bash
# Builds out/fyi-x86_64.iso: fyi for PCs, as a live USB that boots
# on BIOS and UEFI (real PCs and VMs alike) and can install itself to a disk
# with "Install fyi" (usr/local/bin/fyi-install).
#
# Runs as root in an Arch Linux x86-64 container (make iso):
#
#   docker run --rm --privileged -v "$PWD:/work" archlinux:latest /work/distro/iso/build-iso.sh
#
# The profile is Arch's own minimal "baseline" archiso profile for booting,
# with fyi on top: its packages and files (../packages.txt, ../install-files.sh,
# ../rootfs), plus what a PC needs (packages.txt here, stage/ here).
set -euo pipefail

iso="$(cd "$(dirname "$0")" && pwd)"
distro="$(dirname "$iso")"
repo="$(dirname "$distro")"
out="${FYI_OUT:-$repo/out}"
work="$(mktemp -d /var/tmp/fyi-iso.XXXXXX)"
trap 'rm -rf "$work"' EXIT
profile="$work/profile"
air="$profile/airootfs"

version="${FYI_VERSION:-$(cat "$repo/VERSION")}"
[[ -n $version ]] || { echo "VERSION is empty" >&2; exit 1; }

# --- build tools --------------------------------------------------------------
# Containers can't see pacman's disk space and don't allow its download sandbox.
sed -i -e 's/^CheckSpace/#CheckSpace/' -e '/^\[options\]/a DisableSandbox' /etc/pacman.conf
pacman -Syu --noconfirm --needed archiso grub syslinux git base-devel cmake ninja pkgconf >/dev/null

# --- profile: Arch's baseline, for booting only ---------------------------------
base=/usr/share/archiso/configs/baseline
mkdir -p "$air/etc/mkinitcpio.conf.d" "$air/etc/systemd"
cp -r "$base/efiboot" "$base/grub" "$base/syslinux" "$base/pacman.conf" "$profile/"
cp "$base/airootfs/etc/locale.conf" "$air/etc/"
cp -P "$base/airootfs/etc/localtime" "$air/etc/"
cp "$base/airootfs/etc/mkinitcpio.conf.d/archiso.conf" "$air/etc/mkinitcpio.conf.d/"
# Keeps the live system from mounting the PC's own partitions by itself.
cp -rP "$base/airootfs/etc/systemd/system-generators" "$air/etc/systemd/"
# Its menus say fyi, not Arch Linux.
find "$profile/efiboot" "$profile/grub" "$profile/syslinux" -type f -name '*.c*' \
  -exec sed -i 's/Arch Linux/fyi/g' {} +

# --- packages: fyi's, plus a PC's ---------------------------------------------
{
  grep -Ev '^\s*(#|$)' "$distro/packages.txt"
  grep -Ev '^\s*(#|$)' "$iso/packages.txt"
} | sort -u >"$profile/packages.x86_64"

# --- fyi's files -----------------------------------------------------------------
# mkarchiso copies airootfs in before it installs the packages, and some of
# fyi's files replace ones that packages ship (sway's config, nftables.conf,
# ...). So fyi's files wait in a stage, and a pacman hook that runs after
# every package is in copies them over and removes itself (airootfs/etc/pacman.d/hooks).
stage="$air/var/lib/fyi-iso/stage"
mkdir -p "$stage"
cp -r "$distro/rootfs/." "$stage/"
"$distro/install-files.sh" "$stage"
install -Dm644 "$distro/themes/fractal/waybar.css" "$stage/etc/xdg/waybar/style.css"
cp -r "$iso/stage/." "$stage/"
cp -r "$iso/airootfs/." "$air/"

# The apps in apps.txt (none for now), each at its pinned commit.
apps="$work/apps"
while read -r name repo_url commit _cmd; do
  git init -q "$apps/src-$name"
  git -C "$apps/src-$name" fetch -q --depth 1 "$repo_url" "$commit"
  git -C "$apps/src-$name" checkout -q FETCH_HEAD
  bash "$distro/apps/$name.sh" "$apps/src-$name" "$stage" </dev/null
done < <(grep -Ev '^\s*(#|$)' "$distro/apps.txt")

# Services, enabled the way systemctl would.
want() { # want <target> <unit> [<unit dir>]
  local dir="${3:-/usr/lib/systemd/system}"
  mkdir -p "$stage/etc/systemd/system/$1.wants"
  ln -sf "$dir/$2" "$stage/etc/systemd/system/$1.wants/$2"
}
want multi-user.target NetworkManager.service
want multi-user.target systemd-resolved.service
want multi-user.target nftables.service
want multi-user.target fyi-pacman-init.service /etc/systemd/system
want sysinit.target systemd-timesyncd.service
ln -sf /usr/lib/systemd/system/NetworkManager-dispatcher.service \
  "$stage/etc/systemd/system/dbus-org.freedesktop.nm-dispatcher.service"
ln -sf /usr/lib/systemd/system/systemd-resolved.service \
  "$stage/etc/systemd/system/dbus-org.freedesktop.resolve1.service"
# Only NetworkManager may run the network. A first boot turns on what systemd
# recommends, its own network service included, and two of them get in each
# other's way (or hold up the start for two minutes).
for unit in systemd-networkd.service systemd-networkd.socket systemd-networkd-wait-online.service; do
  ln -sf /dev/null "$stage/etc/systemd/system/$unit"
done
# Straight into airootfs, not the stage: during the build, pacstrap's chroot
# has the build machine's resolv.conf mounted over this path.
ln -sf /run/systemd/resolve/stub-resolv.conf "$air/etc/resolv.conf"

# --- profiledef: mkarchiso copies airootfs without its modes, so list them -------
{
  cat <<EOF
#!/usr/bin/env bash
# shellcheck disable=SC2034
iso_name="fyi"
iso_label="FYI_$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y%m)"
iso_publisher="fyi <https://github.com/noisyloop/fyi>"
iso_application="fyi live and installer"
iso_version="$version"
install_dir="arch"
buildmodes=('iso')
bootmodes=('bios.syslinux' 'uefi.grub')
pacman_conf="pacman.conf"
airootfs_image_type="erofs"
airootfs_image_tool_options=('-zlzma,109' -E 'ztailpacking')
file_permissions=(
EOF
  (cd "$air" && find . -type f -perm -u+x -printf '%P\n') | sort |
    while read -r f; do printf '  ["/%s"]="0:0:755"\n' "$f"; done
  (cd "$air" && find var/lib/fyi-iso/stage/etc/sudoers.d -type f -printf '%p\n') | sort |
    while read -r f; do printf '  ["/%s"]="0:0:440"\n' "$f"; done
  echo ')'
} >"$profile/profiledef.sh"

# --- build ---------------------------------------------------------------------
mkdir -p "$out"
mkarchiso -v -r -w "$work/mkarchiso" -o "$work/out" "$profile"
built=("$work/out"/fyi-*.iso)
name="fyi-x86_64.iso"   # no version in it, so a link to the latest one keeps working
mv "${built[0]}" "$out/$name"
# GitHub releases take files under 2 GiB: say so here, not when publishing.
size=$(stat -c %s "$out/$name")
if ((size >= 2 * 1024 ** 3)); then
  echo "$name is $((size / 1024 ** 2)) MiB: over GitHub's 2 GiB limit for a release file." >&2
  echo "Leave something out of packages.txt (here or in ../packages.txt)." >&2
  exit 1
fi
(cd "$out" && sha256sum "$name" >"$name.sha256")
echo "built $out/$name ($(du -h "$out/$name" | cut -f1))"
