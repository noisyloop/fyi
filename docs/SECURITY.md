# Security review

December 2026, of everything in this repository: the installer and updater, the session
scripts, the shell and apps, and the ISO and its installer. It was done by reading the code;
nobody has attacked a running system. To report a vulnerability, open an issue.

## Fixed

| Severity | What | Now |
|---|---|---|
| High | The installer and `fyi-update` ran code from a different repository than this one | Both use this repository only, in a folder of its own (`~/.local/share/fyi`) |
| Medium | Window titles, song tags and notifications were shown as possible markup. A web page chooses its window's title, so it could make the panel load a picture from any address | Always plain text (`Bar.qml`, `Launcher.qml`, `Toasts.qml`, `music.qml`) |
| Medium | A notification's icon could be a web address, which the shell fetched | Only local files, icon names and pictures sent by the app (`Notifications.qml`) |
| Medium | **Log out** on an installed PC went back to a text console that was still logged in | Leaving the desktop logs out (`.bash_profile`). A shell stays only if the desktop couldn't start |
| Medium | Extra apps were built from whatever was newest on a branch, as root for the ISO | `distro/apps.txt` takes a full commit. The list is empty for now |
| Low | Without `XDG_RUNTIME_DIR`, Sway's config and the PID files went to fixed names in `/tmp`, where another user could put their own first | They go to `~/.local/state` |
| Low | A `curl … \| bash` cut short could run half a line, such as a shortened `rm -rf` | Nothing runs until the whole script has arrived |
| Low | The browser preview loaded fonts from Google | It loads nothing from the internet |
| Medium | Nothing locked the screen of an unattended PC | `fyi-lock`: by hand, after 10 minutes, and before sleep. It uses Wayland's lock protocol, so the screen stays locked even if the lock program crashes |
| Medium | An installed PC's disk could be read by anyone who had it | The installer encrypts it by default (LUKS2), with a recovery key. The passphrase never appears in a command line |

The GitHub workflows are gone too. One of them published releases by itself when a tag or a
certain file was pushed, with write access to the repository.

## Checked, and fine

- No secrets in the files.
- No default password. The first one is chosen through one sudo rule for one script with no
  arguments, which works once.
- SSH is off, and takes keys only if it's turned on.
- The firewall on installed PCs drops everything inbound.
- Changing the network needs no password for someone sitting at the PC who may use sudo, and
  only for five named actions. Remote logins and other users don't get that.
- pacman's signing keys are made on each PC, never shipped. Package signatures are checked.
- The disk installer lists disks, leaves out its own USB stick, and needs the word `erase`.
  The password never appears in a command line.
- The music player checks each file with an allowlist before playing it.

## Still open

- **The lock covers one screen, not every login.** If you also log in on a text console
  (<kbd>Ctrl</kbd>+<kbd>Alt</kbd>+<kbd>F3</kbd>), log out there yourself. And if you started fyi
  from one by hand and it crashes, that console is left open; from the login screen, or on a PC
  installed from the ISO, it isn't.
- **The partition the PC starts from isn't encrypted or checked.** Someone with the PC in hand
  could change the kernel there to catch the passphrase. Secure Boot, below, is what would stop it.
- **What was on a disk before isn't wiped** when it's encrypted, except on SSDs that can drop it
  all at once. On a hard disk with old private files, overwrite it first.
- **Secure Boot has to be off** for the ISO.
- **Updates trust GitHub and this repository.** `fyi-update` installs the newest `main`, as
  root; commits aren't signed or checked. Protect the account with two-factor sign-in and the
  branch with a rule.
- **The ISO has a checksum, not a signature,** and it's built in `archlinux:latest`, unpinned,
  in a privileged container. Build it on a machine you trust.
- **Programs aren't sandboxed from each other.** As on most desktops, anything you run can
  read your files, and any Wayland program can use Sway's control socket.
