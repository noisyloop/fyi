<h1 align="center">fyi</h1>

<p align="center"><b>A fractal-themed Linux desktop for Arch-based systems.</b><br>
Floating windows, a panel along the bottom, and everything within reach of the mouse.</p>

<p align="center"><img src="docs/screenshots/desktop.png" alt="The desktop (browser preview): a terminal and the Fractals app floating over a live 3D fractal, with a panel along the bottom" width="860"></p>

The desktop is called **btw**, and so are its commands. It's early days: it runs on
[Sway](https://swaywm.org), with its own panel, app menu and notifications written in QML on
[Quickshell](https://quickshell.org). It's Linux only.

- [Install it on your Linux](#install), next to the desktop you already have
- [Try it on a PC](#try-btw-on-a-pc) from a USB stick, or in a virtual machine
- [Look at it in a browser](#browser-preview) first

## Install

btw installs on an existing Arch-based system (Arch, CachyOS, EndeavourOS, Garuda, …). It
goes next to the desktop you already have, as its own **btw** session: nothing about your
current desktop changes, and you choose between them when you log in.

```sh
git clone https://github.com/noisyloop/fyi.git
cd fyi
./install.sh
```

or, without a clone:

```sh
curl -fsSL https://raw.githubusercontent.com/noisyloop/fyi/main/install.sh | bash
```

Run it as your normal user; it asks for your password when it needs sudo. It:

- installs the packages with pacman: Sway, swaybg, waybar, foot, fuzzel, mako, libnotify,
  Quickshell, polkit, xdg-utils, jq, Qt Multimedia and the IBM Plex and DejaVu fonts. Ones
  you already have are skipped, and any your repos don't carry are skipped with a warning.
- puts btw's scripts in `/usr/local/bin` (`btw-session`, `btw-update`, `btw-menu`, …) and
  everything else in `/usr/share/btw`, and adds **btw** to your app menu and login screen.
- replaces any btw that's already installed, removing the old version's files first.

btw keeps its own configs in `/usr/share/btw/config` and hands them straight to each
program, so it never reads or changes your own waybar, mako or Sway settings. Its few
remembered choices are in `~/.config/btw`.

If pacman says it can't find a package version, your package lists are out of date: run
`sudo pacman -Syu` first, then `./install.sh` again.

## Start btw

**As your whole desktop:** log out, open the session menu on the login screen (usually a
button or gear icon near the password box), choose **btw** and log in. Or from a text
console: <kbd>Ctrl</kbd>+<kbd>Alt</kbd>+<kbd>F3</kbd>, log in, and run `btw-session`.

**In a window**, to try it out: open **btw** from your app menu, or run `btw-session` in a
terminal. Close the window to leave it. The desktop around the window sees the keyboard
first and keeps the shortcuts it uses itself (<kbd>Alt</kbd>+<kbd>Tab</kbd> and
<kbd>Alt</kbd>+<kbd>F4</kbd>, usually), so use the mouse there. Notifications keep showing
in your own desktop.

## Use it

Everything works with the mouse:

- **▲ btw** in the panel opens the app menu: search, browse by category, and log out,
  restart or shut down under **Power**.
- **The panel** lists the open windows. Click one to bring it up, click it again to minimize
  it, and middle-click it or use its **×** to close it.
- **Windows** float. Drag the title bar to move one and its border to resize it. Right-click
  the title bar to maximize or restore, middle-click it to close. (Sway draws no buttons on
  title bars; apps that draw their own, like Firefox, keep theirs.)

The shortcuts are the usual ones. The logo key isn't used for anything.

| Keys | Action |
|---|---|
| <kbd>Alt</kbd>+<kbd>F1</kbd>, <kbd>Alt</kbd>+<kbd>F2</kbd> or <kbd>Alt</kbd>+<kbd>Space</kbd> | App menu |
| <kbd>Ctrl</kbd>+<kbd>Alt</kbd>+<kbd>T</kbd> | Terminal |
| <kbd>Ctrl</kbd>+<kbd>Alt</kbd>+<kbd>B</kbd> / <kbd>E</kbd> | Your default browser / file manager |
| <kbd>Alt</kbd>+<kbd>Tab</kbd> | Next window (with <kbd>Shift</kbd>: previous) |
| <kbd>Alt</kbd>+<kbd>F4</kbd> | Close |
| <kbd>Alt</kbd>+<kbd>F9</kbd> / <kbd>F10</kbd> / <kbd>F11</kbd> | Minimize / maximize or restore / full screen |
| <kbd>Ctrl</kbd>+<kbd>Alt</kbd>+<kbd>1</kbd>…<kbd>5</kbd> | Switch workspace (with <kbd>Shift</kbd>: take the window along) |
| <kbd>Ctrl</kbd>+<kbd>Alt</kbd>+<kbd>Delete</kbd> | Log out, restart or shut down |

They're in `distro/rootfs/etc/sway/config`.

The wallpaper is a live 3D fractal, slowly orbiting. Without a GPU to spare, as in most
virtual machines, it's a still picture of the same fractal. Open **Fractals** from the app
menu to pick one and tune its hue, glow and motion, or use a terminal:
`btw wallpaper set mandelbox` (or `mandelbulb`, `sierpinski`, `menger`), and
`btw wallpaper still` or `live`.

From a terminal, `btw` runs btw's tools and opens apps by name: `btw fractals`,
`btw firefox`, `btw update`. `btw` on its own lists the tools, and `btw apps` the
installed apps. `btw bar toggle` switches between btw's own panel and waybar.

### Apps that come with btw

- **Fractals** picks and tunes the wallpaper (`btw fractals`).
- **Music**, a small music player (`btw music`, or `btw music <files or folders>`). It plays
  the songs in `~/Music` (MP3, FLAC, Ogg, Opus, M4A/AAC, WAV and AIFF), with search, shuffle,
  repeat and a waveform of the song that's also the seek bar, so you can follow a song
  even with the sound off. Drop files on it to play them. Keys: <kbd>Space</kbd>
  play/pause, <kbd>←</kbd>/<kbd>→</kbd> seek, <kbd>Ctrl</kbd>+<kbd>←</kbd>/<kbd>→</kbd>
  previous/next, <kbd>/</kbd> search. It's QML (`distro/music`) on Quickshell and Qt
  Multimedia, and reads tags and the waveform with ffmpeg.

  Every song is checked before it plays, because a deliberately broken file is the usual
  way to attack a media player, and FFmpeg goes by what's inside a file, not its name.
  ffprobe opens it allowed only local files (so a playlist dressed up as a song can't
  fetch anything) and only those audio formats; anything else is skipped with "not a
  supported audio file", and the player never opens it.

## Update

```sh
btw-update
```

It downloads the newest btw from this repository into `~/.local/share/fyi/src` and installs
it over the one you have. Next to your own desktop it only updates btw; update the rest of
your system the way you always do. Where btw is the whole system, on a PC installed from the
[ISO](#try-btw-on-a-pc), it updates every package too. `btw-update <branch>` tries a branch,
and `btw-update` on its own goes back to the main version.

## Remove

```sh
./install.sh --uninstall
```

(without a clone: `~/.local/share/fyi/src/install.sh --uninstall`). This deletes every file btw installed and the download in `~/.local/share/fyi/src`, and
leaves your packages alone. To clear btw's remembered settings and logs too:

```sh
rm -rf ~/.config/btw ~/.local/state/btw ~/.local/state/btw-*.log ~/.local/state/sway.log*
```

The packages may be used by other things. Check with `pacman -Qi <package>` ("Required By")
before removing any.

## If something goes wrong

- **btw doesn't open, or closes by itself:** a notification says why. For everything Sway
  says, run `btw-session --foreground` in a terminal, or look at `~/.local/state/sway.log`.
- **Black screen, or Sway won't start:** from a text console,
  `WLR_RENDERER=pixman btw-session` forces CPU drawing, which works on any GPU.
- **No panel, menu or notifications:** look at `~/.local/state/btw-bar.log`, and run
  `btw bar toggle` in a terminal (<kbd>Ctrl</kbd>+<kbd>Alt</kbd>+<kbd>T</kbd>) to switch to
  waybar.
- **btw isn't on the login screen:** some login screens only reread their session list after
  a restart. The text console way always works.

## Try btw on a PC

`btw-x86_64.iso` is a live USB for x86-64 PCs. There is no ready-made download yet:
[build it yourself](#build-the-iso). It boots on BIOS and UEFI, on real PCs and in VMs
(VirtualBox, QEMU, VMware), and doesn't touch the PC's disk until you ask it to.
Write it to a USB stick, for example on Linux (replace `/dev/sdX` with the stick;
everything on it is erased):

```sh
sudo dd if=btw-x86_64.iso of=/dev/sdX bs=4M status=progress oflag=sync
```

or use [Fedora Media Writer](https://github.com/FedoraQt/MediaWriter) or
[balenaEtcher](https://etcher.balena.io) on any system. Boot from it and you're in
the btw desktop. To install btw to a disk, open **Install btw** from the app menu
(or run `btw-install` in a terminal): it asks which disk to use (it's erased) and your
time zone. Secure Boot has to be off for now.

The live USB logs in by itself as `btw`, since no password exists yet, and its welcome
terminal asks you to choose one first: `sudo` asks for it, and the installed btw gets
the same one. Nothing ships with a password everyone knows, and nothing can use sudo
before you've chosen yours. The installed btw doesn't log in by itself: it asks for
that password.

Once it's installed, btw is a normal Arch Linux system: `sudo pacman -S <package>`
installs anything from Arch's repositories, and `btw-update` in a terminal keeps it
up to date. It updates Arch's keyring first, shows Arch's news
since your last update (it says when an update needs you to do something by hand) and
asks before it goes on, then updates every package together and then btw itself. At the
end it lists config files that packages left as `.pacnew` and offers a restart if the
kernel changed. SSH logins stay off; `ssh` and `scp` work for reaching other machines.

### Build the ISO

On any x86-64 Linux with Docker running:

```sh
make iso        # -> out/btw-x86_64.iso (about 1.7 GB) and its .sha256
make iso-test   # boots it in QEMU, installs it to a blank disk and boots that
```

The version comes from `VERSION`. The build container runs with `--privileged`, which
archiso needs. The test needs QEMU, OVMF, e2fsprogs and mtools.

### In a virtual machine

Give the machine 4 GB of memory or more, 2 processors or more and a disk of 12 GB or more.
Boot the ISO, choose a password in the welcome terminal, open **Install btw** from the app
menu, and when it's done remove the ISO from the machine's CD drive before restarting.

**GNOME Boxes:**

1. Install Boxes (`sudo pacman -S gnome-boxes` on Arch, `flatpak install flathub
   org.gnome.Boxes` anywhere) and build `btw-x86_64.iso`.
2. In Boxes: **+**, then **Install from File**, and pick the ISO. If it asks which system
   it is, choose **Arch Linux**.
3. Give it 4 GB of memory or more and a disk of 12 GB or more, then **Create**. It boots into the
   live btw desktop; **Install btw** in the app menu installs it to the box's disk.
4. For the live fractal wallpaper, turn on **3D acceleration** in the box's preferences.
   Without it the desktop still works, with a still picture.

## Browser preview

`desktop/` shows what the desktop looks like, in any browser: open `desktop/index.html`
(or `make preview`). It's a mock-up in JavaScript, and loads nothing from the internet. The
screenshots here are of the preview.

<p align="center"><img src="docs/screenshots/menu.png" alt="The app menu (browser preview)" width="640"></p>

## Security

btw is locked down from the start: no factory password, no SSH server, an always-on firewall
on installed PCs, and media files checked before they're played.
[docs/SECURITY.md](docs/SECURITY.md) has the latest review: what was fixed and what's still
open. [LAB.md](LAB.md) is the lab notebook, with why each protection exists.

## Layout

```
install.sh  installs btw on an existing Arch-based system, as its own login session
distro/     the desktop: rootfs/ (scripts and configs), shell/ (panel, app menu,
            notifications), wallpaper/, music/, themes/, iso/ (the PC ISO), the package
            lists, and install-files.sh (puts btw in place, for both)
desktop/    browser preview
assets/     icons (AppIcon comes from scripts/make-icon.py)
scripts/    the ISO test and the icon generator
docs/       plan, security review, screenshots
LAB.md      the lab notebook: experiments and what we learned
VERSION     the version, for the ISO
```
