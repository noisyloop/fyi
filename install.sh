#!/usr/bin/env bash
# Installs the fyi desktop on an existing Arch-based system (Arch, CachyOS,
# EndeavourOS, ...), next to whatever desktop it already has. It
# replaces any fyi already installed, so it's also how you update.
#
#   ./install.sh                 install the packages, fyi and fyi's apps
#   ./install.sh --no-packages   only copy fyi's files (packages already there)
#   ./install.sh --no-apps       leave out fyi's apps (distro/apps.txt)
#   ./install.sh --uninstall     remove fyi's files (packages are left alone)
#
# Without a checkout, it fetches fyi first (into ~/.local/share/fyi/src):
#   curl -fsSL https://raw.githubusercontent.com/noisyloop/fyi/main/install.sh | bash
# Once installed, fyi-update [branch] fetches the newest fyi and reinstalls it.
#
# fyi becomes a separate "fyi" session: pick it on the login screen, or run
# fyi-session from a text console. It keeps its configs in /usr/share/fyi and
# doesn't touch your ~/.config, so your current desktop stays
# exactly as it is.
set -euo pipefail
{ # bash reads up to the closing brace before it runs anything, so a download
  # that's cut short runs nothing.
REPO="${FYI_REPO:-https://github.com/noisyloop/fyi.git}"
BRANCH="${FYI_BRANCH:-main}"
SRC="${XDG_DATA_HOME:-$HOME/.local/share}/fyi/src"

# Sway and its helpers, the fyi shell, and what the desktop scripts use.
PACKAGES=(
  sway swaybg swaylock swayidle waybar foot fuzzel mako libnotify
  quickshell polkit xdg-utils jq
  qt6-multimedia qt6-multimedia-ffmpeg
  ttf-ibm-plex ttf-dejavu
)
# What fyi's apps (distro/apps.txt) need to build.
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
# fetch fyi into $SRC and run the install.sh there.
here="$(dirname "${BASH_SOURCE[0]:-}")"
if [[ -n "${BASH_SOURCE[0]:-}" && -f "$here/distro/install-files.sh" ]]; then
  cd "$here"
elif [[ "${mode:-}" != uninstall ]]; then
  command -v git >/dev/null || die "git is missing (sudo pacman -S git)."
  step "Fetching fyi"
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
  manifest=/usr/share/fyi/installed-files
  [[ -f $manifest ]] || die "fyi isn't installed here (no $manifest)."
  step "Removing fyi's files"
  mapfile -t files <"$manifest"
  sudo rm -f -- "${files[@]}"
  sudo rm -rf /usr/share/fyi /usr/share/backgrounds/fyi
  rm -rf "$SRC"
  note "Done. The packages are still installed; remove them with pacman if you"
  note "don't need them. Your settings in ~/.config/fyi are left in place."
  if [[ -d $APPS ]]; then
    note ""
    note "fyi's apps are still installed. To remove one, run its uninstall.sh:"
    for d in "$APPS"/*/; do note "  $d""uninstall.sh"; done
  fi
  exit 0
fi

# No apps listed: nothing to fetch, and no build tools needed.
grep -Eqv '^\s*(#|$)' distro/apps.txt || apps=no
command -v pacman >/dev/null || die "this needs an Arch-based system with pacman."
[[ -x distro/install-files.sh ]] || die "run this from an fyi checkout (distro/ is missing)."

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

step "Installing fyi"
# Replace any fyi already installed: remove its files first, so nothing from
# an older version is left behind.
if [[ -f /usr/share/fyi/installed-files ]]; then
  mapfile -t old </usr/share/fyi/installed-files
  sudo rm -f -- "${old[@]}"
  note "replaced the fyi that was installed"
fi
sudo distro/install-files.sh /
# So app menus find the new icon right away.
if command -v gtk-update-icon-cache >/dev/null; then
  sudo gtk-update-icon-cache -qtf /usr/share/icons/hicolor || true
fi
note "scripts in /usr/local/bin, everything else in /usr/share/fyi"

# fyi's apps build and install as you, into ~/.local, with their own
# installers. One that fails doesn't stop fyi: it says so and carries on.
install_apps() {
  local name repo commit cmd dir
  while read -r name repo commit cmd; do
    [[ -z $name || $name == \#* ]] && continue
    dir="$APPS/$name"
    if [[ ! -d $dir/.git ]] && { command -v "$cmd" >/dev/null || [[ -x $HOME/.local/bin/$cmd ]]; }; then
      note "$name: already installed (not by fyi); left as it is"
      continue
    fi
    note "$name: fetching"
    { git init -q "$dir" && git -C "$dir" fetch -q --depth 1 "$repo" "$commit" &&
      git -C "$dir" checkout -q --force FETCH_HEAD; } || { note "warning: couldn't fetch $name; skipped"; continue; }
    note "$name: building (this can take a few minutes the first time)"
    if (cd "$dir" && bash ./install.sh) >"$APPS/$name.log" 2>&1; then
      note "$name: installed"
    else
      note "warning: $name didn't install; fyi works without it. Details: $APPS/$name.log"
    fi
  done <distro/apps.txt
}
if [[ $apps == yes ]]; then
  step "Installing fyi's apps"
  install_apps
fi

step "Done"
# fyi is the whole system (installed from the PC ISO): it's already your desktop.
if [[ -f /usr/local/lib/fyi/whole-os ]]; then
  note "Log out and back in (app menu, Power) to use the new fyi."
  exit 0
fi
note "Try it in a window: open fyi from your app menu (or run fyi-session)."
note "Close the window to leave it."
note ""
note "Or as your whole desktop: log out and choose \"fyi\" on the login screen,"
note "or switch to a text console (Ctrl+Alt+F3), log in, and run: fyi-session"
note ""
note "The panel at the bottom has the app menu and your windows. Shortcuts:"
note "Alt+F1 apps, Ctrl+Alt+T terminal, Alt+Tab windows, Alt+F4 close,"
note "Ctrl+Alt+L lock, Ctrl+Alt+Delete leave."
note ""
note "From a terminal, fyi opens fyi's tools and apps: fyi fractals, fyi music."
note "To update fyi later: fyi update"
note "To remove fyi: ./install.sh --uninstall"
exit 0
}
