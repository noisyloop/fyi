# btw plan

A Linux desktop that looks like nothing else and works the way people expect: floating
windows, a panel, an app menu, and the usual shortcuts.

Identity: **btw is fractal.** Recursive and self-similar, from the app icon to the boot
splash, the wallpaper and the desktop theme.

Linux only for now: an installer for Arch-based systems, and an ISO for PCs.

## Done

- [x] **btw on any Arch system.** `install.sh` installs btw as its own Sway session next to
      the existing desktop, with its configs in `/usr/share/btw`.
- [x] **PC ISO.** A live USB that installs itself, built with archiso (`make iso`).
- [x] **btw shell.** Panel, app menu and notifications in QML on Quickshell
      (`distro/shell/`). Only `Sway.qml` knows the compositor.
- [x] **Apps.** Fractals and Music.
- [x] **Classic desktop.** Floating windows, a panel with the open windows, and no logo-key
      shortcuts.

## Next

- [ ] **Try the classic desktop on real hardware,** then drop waybar, fuzzel and mako if the
      shell holds up.
- [ ] **Lock screen,** by hand and when idle.
- [ ] **Disk encryption** in the installer.
- [ ] **Window buttons.** Sway can't draw minimize, maximize and close on title bars; a
      compositor that can would need its own version of `Sway.qml`.
- [ ] **Settings** for keyboard layout, displays and sound.
- [ ] **Boot splash** from the same fractals.
