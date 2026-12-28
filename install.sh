#!/usr/bin/env bash
# Installs the btw desktop on an existing Arch-based system (Arch, CachyOS,
# EndeavourOS, ...), next to whatever desktop it already has. It
# replaces any btw already installed, so it's also how you update.
#
#   ./install.sh                 install the packages, btw and btw's apps
#   ./install.sh --no-packages   only copy btw's files (packages already there)
#   ./install.sh --no-apps       leave out btw's apps (distro/apps.txt)
#   ./install.sh --uninstall     remove btw's files (packages are left alone)
#
# Without a checkout, it fetches btw first (into ~/.local/share/fyi/src):
#   curl -fsSL https://raw.githubusercontent.com/noisyloop/fyi/main/install.sh | bash
# Once installed, btw-update [branch] fetches the newest btw and reinstalls it.
#
# btw becomes a separate "btw" session: pick it on the login screen, or run
# btw-session from a text console. It keeps its configs in /usr/share/btw and
# doesn't touch your ~/.config, so your current desktop stays
# exactly as it is.
set -euo pipefail
{ # bash reads up to the closing brace before it runs anything, so a download
  # that's cut short runs nothing.
REPO="${BTW_REPO:-https://github.com/noisyloop/fyi.git}"
BRANCH="${BTW_BRANCH:-main}"
SRC="${XDG_DATA_HOME:-$HOME/.local/share}/fyi/src"

# Sway and its helpers, the btw shell, and what the desktop scripts use.
PACKAGES=(
  sway swaybg waybar foot fuzzel mako libnotify
  quickshell polkit xdg-utils jq
  qt6-multimedia qt6-multimedia-ffmpeg
  ttf-ibm-plex ttf-dejavu
)
# What btw's apps (distro/apps.txt) need to build.
APP_PACKAGES=(base-devel cmake ninja pkgconf git)
APPS="${XDG_DATA_HOME:-$HOME/.local/share}/fyi/apps"

step() { printf '\n\033[1;32m==> %s\033[0m\n' "$*"; }
note() { printf '    %s\n' "$*"; }
die() { printf '\n\033[1;31minstall: %s\033[0m\n' "$*" >&2; exit 1; }

packages=yes
apps=yes
for arg in "$@"; do
  case "$arg" in
  --no-packages) packages=no ;;
  --no-apps) apps=no ;;
  --uninstall) mode=uninstall ;;
  -h | --help)
    sed -n '2,18p' "${BASH_SOURCE[0]:-$0}" | sed 's/^# \{0,1\}//'
    exit 0
    ;;
  *) die "unknown option $arg (try --help)" ;;
  esac
done

# Run from a checkout, install that checkout. Otherwise (curl ... | bash),
# fetch btw into $SRC and run the install.sh there.
here="$(dirname "${BASH_SOURCE[0]:-}")"
if [[ -n "${BASH_SOURCE[0]:-}" && -f "$here/distro/install-files.sh" ]]; then
  cd "$here"
elif [[ "${mode:-}" != uninstall ]]; then
  command -v git >/dev/null || die "git is missing (sudo pacman -S git)."
  step "Fetching btw"
  if [[ -d "$SRC/.git" ]]; then
    git -C "$SRC" fetch -q --depth 1 origin "$BRANCH"
    git -C "$SRC" reset -q --hard FETCH_HEAD
  else
    mkdir -p "$(dirname "$SRC")"
    git clone -q --depth 1 --branch "$BRANCH" "$REPO" "$SRC"
  fi
  exec bash "$SRC/install.sh" "$@"
fi

[[ $EUID -ne 0 ]] || die "run this as your normal user; it asks for sudo when it needs it."
command -v sudo >/dev/null || die "sudo is missing."

if [[ "${mode:-}" == uninstall ]]; then
  manifest=/usr/share/btw/installed-files
  [[ -f $manifest ]] || die "btw isn't installed here (no $manifest)."
  step "Removing btw's files"
  mapfile -t files <"$manifest"
  sudo rm -f -- "${files[@]}"
  sudo rm -rf /usr/share/btw /usr/share/backgrounds/btw
  rm -rf "$SRC"
  note "Done. The packages are still installed; remove them with pacman if you"
  note "don't need them. Your settings in ~/.config/btw are left in place."
  if [[ -d $APPS ]]; then
    note ""
    note "btw's apps are still installed. To remove one, run its uninstall.sh:"
    for d in "$APPS"/*/; do note "  $d""uninstall.sh"; done
  fi
  exit 0
fi

# No apps listed: nothing to fetch, and no build tools needed.
grep -Eqv '^\s*(#|$)' distro/apps.txt || apps=no
command -v pacman >/dev/null || die "this needs an Arch-based system with pacman."
[[ -x distro/install-files.sh ]] || die "run this from a btw checkout (distro/ is missing)."

if [[ $packages == yes ]]; then
  step "Installing packages"
  # No -Sy here: a sync without a full upgrade can leave Arch half-updated.
  # If pacman can't find a package version, update first (sudo pacman -Syu).
  wanted=()
  all=("${PACKAGES[@]}")
  [[ $apps == yes ]] && all+=("${APP_PACKAGES[@]}")
  for p in "${all[@]}"; do
    # base-devel is a package on Arch and a group on some derivatives.
    if pacman -Si "$p" >/dev/null 2>&1 || pacman -Sg "$p" >/dev/null 2>&1; then
      wanted+=("$p")
    else
      note "warning: $p isn't in your repos; skipped"
    fi
  done
  sudo pacman -S --needed --noconfirm "${wanted[@]}"
fi

step "Installing btw"
# Replace any btw already installed: remove its files first, so nothing from
# an older version is left behind.
if [[ -f /usr/share/btw/installed-files ]]; then
  mapfile -t old </usr/share/btw/installed-files
  sudo rm -f -- "${old[@]}"
  note "replaced the btw that was installed"
fi
sudo distro/install-files.sh /
# So app menus find the new icon right away.
if command -v gtk-update-icon-cache >/dev/null; then
  sudo gtk-update-icon-cache -qtf /usr/share/icons/hicolor || true
fi
note "scripts in /usr/local/bin, everything else in /usr/share/btw"

# btw's apps build and install as you, into ~/.local, with their own
# installers. One that fails doesn't stop btw: it says so and carries on.
install_apps() {
  local name repo commit cmd dir
  while read -r name repo commit cmd; do
    [[ -z $name || $name == \#* ]] && continue
    dir="$APPS/$name"
    if [[ ! -d $dir/.git ]] && { command -v "$cmd" >/dev/null || [[ -x $HOME/.local/bin/$cmd ]]; }; then
      note "$name: already installed (not by btw); left as it is"
      continue
    fi
    note "$name: fetching"
    { git init -q "$dir" && git -C "$dir" fetch -q --depth 1 "$repo" "$commit" &&
      git -C "$dir" checkout -q --force FETCH_HEAD; } || { note "warning: couldn't fetch $name; skipped"; continue; }
    note "$name: building (this can take a few minutes the first time)"
    if (cd "$dir" && bash ./install.sh) >"$APPS/$name.log" 2>&1; then
      note "$name: installed"
    else
      note "warning: $name didn't install; btw works without it. Details: $APPS/$name.log"
    fi
  done <distro/apps.txt
}
if [[ $apps == yes ]]; then
  step "Installing btw's apps"
  install_apps
fi

step "Done"
# btw is the whole system (installed from the PC ISO): it's already your desktop.
if [[ -f /usr/local/lib/btw/whole-os ]]; then
  note "Log out and back in (app menu, Power) to use the new btw."
  exit 0
fi
note "Try it in a window: open btw from your app menu (or run btw-session)."
note "Close the window to leave it."
note ""
note "Or as your whole desktop: log out and choose \"btw\" on the login screen,"
note "or switch to a text console (Ctrl+Alt+F3), log in, and run: btw-session"
note ""
note "The panel at the bottom has the app menu and your windows. Shortcuts:"
note "Alt+F1 apps, Ctrl+Alt+T terminal, Alt+Tab windows, Alt+F4 close,"
note "Ctrl+Alt+Delete leave."
note ""
note "From a terminal, btw opens btw's tools and apps: btw fractals, btw music."
note "To update btw later: btw update"
note "To remove btw: ./install.sh --uninstall"
exit 0
}
