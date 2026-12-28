#!/usr/bin/env bash
# Copies the fyi desktop into a root directory: the scripts, configs, shell,
# theme and wallpaper, and an "fyi" entry for the login screen's session list.
# Used by iso/build-iso.sh (the PC ISO) and ../install.sh (an existing Arch
# system, with root /).
#
#   distro/install-files.sh <root>
#
# fyi's programs read their configs from /usr/share/fyi/config, passed on the
# command line, so they never use or change the configs in a user's ~/.config.
# Every file installed is listed in /usr/share/fyi/installed-files, which
# install.sh --uninstall uses.
set -euo pipefail

src="$(cd "$(dirname "$0")" && pwd)"
root="${1:?usage: install-files.sh <root>}"
manifest=()

put() { # put <mode> <source> <destination below root>
  install -Dm"$1" "$2" "$root$3"
  manifest+=("$3")
}

for bin in fyi fyi-session fyi-bar fyi-apps fyi-launch fyi-menu fyi-open fyi-update fyi-wallpaper fyi-fractals fyi-welcome fyi-music fyi-window fyi-lock fyi-network; do
  put 755 "$src/rootfs/usr/local/bin/$bin" "/usr/local/bin/$bin"
done

# The first password of an fyi that starts without one (the live
# USB); it does nothing anywhere else.
put 755 "$src/rootfs/usr/local/lib/fyi/set-password" /usr/local/lib/fyi/set-password

conf=/usr/share/fyi/config
put 644 "$src/rootfs/etc/sway/config" "$conf/sway/config"
put 644 "$src/rootfs/etc/xdg/waybar/config.jsonc" "$conf/waybar/config.jsonc"
put 644 "$src/themes/fractal/waybar.css" "$conf/waybar/style.css"
put 644 "$src/rootfs/etc/xdg/mako/config" "$conf/mako/config"
put 644 "$src/rootfs/etc/xdg/fuzzel/fuzzel.ini" "$conf/fuzzel/fuzzel.ini"
put 644 "$src/rootfs/etc/xdg/swaylock/config" "$conf/swaylock/config"
put 644 "$src/rootfs/etc/xdg/foot/foot.ini" "$conf/foot/foot.ini"
put 644 "$src/rootfs/etc/xdg/fastfetch/config.jsonc" "$conf/fastfetch/config.jsonc"
put 644 "$src/rootfs/etc/xdg/fastfetch/logo.txt" "$conf/fastfetch/logo.txt"

for f in "$src"/shell/*.qml; do
  put 644 "$f" "/usr/share/fyi/shell/$(basename "$f")"
done
for f in "$src"/wallpaper/{shell,Settings,Theme,fractals}.qml "$src"/wallpaper/*.frag.qsb; do
  put 644 "$f" "/usr/share/fyi/wallpaper/$(basename "$f")"
done
for f in "$src"/themes/fractal/*; do
  [[ -f $f ]] && put 644 "$f" "/usr/share/fyi/themes/fractal/$(basename "$f")"
done
# A still of each fractal, for when the wallpaper can't be live (no GPU), and
# fractal.png, the default, for anything that wants one picture.
for f in "$src"/themes/fractal/stills/*.png; do
  put 644 "$f" "/usr/share/backgrounds/fyi/$(basename "$f")"
done
put 644 "$src/themes/fractal/stills/mandelbulb.png" /usr/share/backgrounds/fyi/fractal.png
put 644 "$src/fyi.desktop" /usr/share/wayland-sessions/fyi.desktop
# An app-menu entry that opens fyi in a window inside another desktop, and the
# icon for it.
put 644 "$src/fyi-app.desktop" /usr/share/applications/fyi.desktop
put 644 "$src/fyi-fractals.desktop" /usr/share/applications/fyi-fractals.desktop
# Music, fyi's music player.
for f in "$src"/music/*.qml; do
  put 644 "$f" "/usr/share/fyi/music/$(basename "$f")"
done
put 644 "$src/fyi-music.desktop" /usr/share/applications/fyi-music.desktop
put 644 "$src/../assets/MusicIcon.svg" /usr/share/icons/hicolor/scalable/apps/fyi-music.svg
put 644 "$src/../assets/AppIcon.svg" /usr/share/icons/hicolor/scalable/apps/fyi.svg
put 644 "$src/../assets/AppIcon.png" /usr/share/pixmaps/fyi.png

manifest+=(/usr/share/fyi/installed-files)
mkdir -p "$root/usr/share/fyi"
printf '%s\n' "${manifest[@]}" >"$root/usr/share/fyi/installed-files"
