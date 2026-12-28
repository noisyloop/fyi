<h1 align="center">fyi</h1>

<p align="center"><b>A fractal-themed Linux desktop for Arch-based systems.</b><br>
Floating windows, a panel along the bottom, and everything within reach of the mouse.</p>

<p align="center"><img src="docs/screenshots/desktop.png" alt="The desktop (browser preview): a terminal and the Fractals app floating over a live 3D fractal, with a panel along the bottom" width="860"></p>

It's early days: fyi runs on
[Sway](https://swaywm.org), with its own panel, app menu and notifications written in QML on
[Quickshell](https://quickshell.org). It's Linux only.

- [Install it on your Linux](#install), next to the desktop you already have
- [Try it on a PC](#try-fyi-on-a-pc) from a USB stick, or in a virtual machine
- [Look at it in a browser](#browser-preview) first

## Install

fyi installs on an existing Arch-based system (Arch, CachyOS, EndeavourOS, Garuda, …). It
goes next to the desktop you already have, as its own **fyi** session: nothing about your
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

- installs the packages with pacman: Sway, swaybg, swaylock, swayidle, waybar, foot, fuzzel, mako, libnotify,
  Quickshell, polkit, xdg-utils, jq, Qt Multimedia and the IBM Plex and DejaVu fonts. Ones
  you already have are skipped, and any your repos don't carry are skipped with a warning.
- puts fyi's scripts in `/usr/local/bin` (`fyi-session`, `fyi-update`, `fyi-menu`, …) and
  everything else in `/usr/share/fyi`, and adds **fyi** to your app menu and login screen.
- replaces any fyi that's already installed, removing the old version's files first.

fyi keeps its own configs in `/usr/share/fyi/config` and hands them straight to each
program, so it never reads or changes your own waybar, mako or Sway settings. Its few
remembered choices are in `~/.config/fyi`.

If pacman says it can't find a package version, your package lists are out of date: run
`sudo pacman -Syu` first, then `./install.sh` again.

## Start fyi

**As your whole desktop:** log out, open the session menu on the login screen (usually a
button or gear icon near the password box), choose **fyi** and log in. Or from a text
console: <kbd>Ctrl</kbd>+<kbd>Alt</kbd>+<kbd>F3</kbd>, log in, and run `fyi-session`.

**In a window**, to try it out: open **fyi** from your app menu, or run `fyi-session` in a
terminal. Close the window to leave it. The desktop around the window sees the keyboard
first and keeps the shortcuts it uses itself (<kbd>Alt</kbd>+<kbd>Tab</kbd> and
<kbd>Alt</kbd>+<kbd>F4</kbd>, usually), so use the mouse there. Notifications keep showing
in your own desktop.

## Use it

Everything works with the mouse:

- **▲ fyi** in the panel opens the app menu: search, browse by category, and lock, log out,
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
| <kbd>Ctrl</kbd>+<kbd>Alt</kbd>+<kbd>L</kbd> | Lock the screen |
| <kbd>Ctrl</kbd>+<kbd>Alt</kbd>+<kbd>Delete</kbd> | Lock, log out, restart or shut down |

They're in `distro/rootfs/etc/sway/config`.

The screen locks by itself after 10 minutes without input, and before the PC sleeps; your
password unlocks it. A playing video holds it off. `fyi lock after 20` changes the time, and
`fyi lock after never` leaves only locking by hand and before sleep; both apply the next time
you log in. In a window, fyi leaves locking to the desktop around it. After three wrong
passwords, Arch refuses all of them for ten minutes, the right one too.

The wallpaper is a live 3D fractal, slowly orbiting. Without a GPU to spare, as in most
virtual machines, it's a still picture of the same fractal. Open **Fractals** from the app
menu to pick one and tune its hue, glow and motion, or use a terminal:
`fyi wallpaper set mandelbox` (or `mandelbulb`, `sierpinski`, `menger`), and
`fyi wallpaper still` or `live`.

From a terminal, `fyi` runs fyi's tools and opens apps by name: `fyi fractals`,
`fyi firefox`, `fyi update`. `fyi` on its own lists the tools, and `fyi apps` the
installed apps. `fyi bar toggle` switches between fyi's own panel and waybar.

### Apps that come with fyi

- **Fractals** picks and tunes the wallpaper (`fyi fractals`).
- **Music**, a small music player (`fyi music`, or `fyi music <files or folders>`). It plays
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
fyi-update
```

It downloads the newest fyi from this repository into `~/.local/share/fyi/src` and installs
it over the one you have. Next to your own desktop it only updates fyi; update the rest of
your system the way you always do. Where fyi is the whole system, on a PC installed from the
[ISO](#try-fyi-on-a-pc), it updates every package too. `fyi-update <branch>` tries a branch,
and `fyi-update` on its own goes back to the main version.

## Remove

```sh
./install.sh --uninstall
```

(without a clone: `~/.local/share/fyi/src/install.sh --uninstall`). This deletes every file fyi installed and the download in `~/.local/share/fyi/src`, and
leaves your packages alone. To clear fyi's remembered settings and logs too:

```sh
rm -rf ~/.config/fyi ~/.local/state/fyi ~/.local/state/fyi-*.log ~/.local/state/sway.log*
```

The packages may be used by other things. Check with `pacman -Qi <package>` ("Required By")
before removing any.

## If something goes wrong

- **fyi doesn't open, or closes by itself:** a notification says why. For everything Sway
  says, run `fyi-session --foreground` in a terminal, or look at `~/.local/state/sway.log`.
- **Black screen, or Sway won't start:** from a text console,
  `WLR_RENDERER=pixman fyi-session` forces CPU drawing, which works on any GPU.
- **No panel, menu or notifications:** look at `~/.local/state/fyi-bar.log`, and run
  `fyi bar toggle` in a terminal (<kbd>Ctrl</kbd>+<kbd>Alt</kbd>+<kbd>T</kbd>) to switch to
  waybar.
- **fyi isn't on the login screen:** some login screens only reread their session list after
  a restart. The text console way always works.

## Try fyi on a PC

`fyi-x86_64.iso` is a live USB for x86-64 PCs. There is no ready-made download yet:
[build it yourself](#build-the-iso). It boots on BIOS and UEFI, on real PCs and in VMs
(VirtualBox, QEMU, VMware), and doesn't touch the PC's disk until you ask it to.
Write it to a USB stick, for example on Linux (replace `/dev/sdX` with the stick;
everything on it is erased):

```sh
sudo dd if=fyi-x86_64.iso of=/dev/sdX bs=4M status=progress oflag=sync
```

or use [Fedora Media Writer](https://github.com/FedoraQt/MediaWriter) or
[balenaEtcher](https://etcher.balena.io) on any system. Boot from it and you're in
the fyi desktop. To install fyi to a disk, open **Install fyi** from the app menu
(or run `fyi-install` in a terminal): it asks which disk to use (it's erased) and your
time zone, and offers to encrypt the disk. Secure Boot has to be off for now.

### Network

A cable works by itself. For Wi-Fi, open **Network** in the app menu, or click
the network in the panel, which shows what you're on: `cable`, or the Wi-Fi's name and
signal, and `no internet` in amber when nothing loads. The app also says what's wrong when something is: nothing
plugged in, Wi-Fi switched off, missing firmware, a sign-in page, or DNS. The Wi-Fi networks
you use on the live USB are there on the installed fyi too.

If Wi-Fi drops or won't connect, choose **make it steadier** there (or run
`fyi network steady`): it turns off power saving and random addresses, which some adapters
handle badly. If it still doesn't work, `fyi network report` saves the details to
`~/fyi-network.txt`. It has network names and hardware addresses but no passwords; read it
before you share it.

### Disk encryption

The installer encrypts the disk (LUKS2) unless you say no. You type the passphrase each time
the PC starts, on a US keyboard layout, before the usual login. Everything is encrypted except
the small partition the PC starts from, which holds the kernel.

At the end it shows a **recovery key** once. Write it down and keep it away from the PC: typed
in place of the passphrase, dashes included, it opens the disk if you forget the passphrase.
Without either, nobody can get the files back.

To change the passphrase, or make a new recovery key (find the partition with `lsblk -f`; it
says `crypto_LUKS`):

```sh
sudo cryptsetup luksChangeKey /dev/sdX3
sudo systemd-cryptenroll --recovery-key /dev/sdX3
```

A disk that already has a system on it can't be encrypted this way without reinstalling.

The live USB logs in by itself as `fyi`, since no password exists yet, and its welcome
terminal asks you to choose one first: `sudo` asks for it, and the installed fyi gets
the same one. Nothing ships with a password everyone knows, and nothing can use sudo
before you've chosen yours. The installed fyi doesn't log in by itself: it asks for
that password.

Once it's installed, fyi is a normal Arch Linux system: `sudo pacman -S <package>`
installs anything from Arch's repositories, and `fyi-update` in a terminal keeps it
up to date. It updates Arch's keyring first, shows Arch's news
since your last update (it says when an update needs you to do something by hand) and
asks before it goes on, then updates every package together and then fyi itself. At the
end it lists config files that packages left as `.pacnew` and offers a restart if the
kernel changed. SSH logins stay off; `ssh` and `scp` work for reaching other machines.

### Build the ISO

On any x86-64 Linux with Docker running:

```sh
make iso        # -> out/fyi-x86_64.iso (about 1.7 GB) and its .sha256
make iso-test   # boots it in QEMU, installs it encrypted to a blank disk and boots that
make iso-test ARGS=--plain   # the same, without encryption
```

The version comes from `VERSION`. The build container runs with `--privileged`, which
archiso needs. The test needs QEMU, OVMF, e2fsprogs and mtools.

### In a virtual machine

Give the machine 4 GB of memory or more, 2 processors or more and a disk of 12 GB or more.
Boot the ISO, choose a password in the welcome terminal, open **Install fyi** from the app
menu, and when it's done remove the ISO from the machine's CD drive before restarting.

**GNOME Boxes:**

1. Install Boxes (`sudo pacman -S gnome-boxes` on Arch, `flatpak install flathub
   org.gnome.Boxes` anywhere) and build `fyi-x86_64.iso`.
2. In Boxes: **+**, then **Install from File**, and pick the ISO. If it asks which system
   it is, choose **Arch Linux**.
3. Give it 4 GB of memory or more and a disk of 12 GB or more, then **Create**. It boots into the
   live fyi desktop; **Install fyi** in the app menu installs it to the box's disk.
4. For the live fractal wallpaper, turn on **3D acceleration** in the box's preferences.
   Without it the desktop still works, with a still picture.

## Browser preview

`desktop/` shows what the desktop looks like, in any browser: open `desktop/index.html`
(or `make preview`). It's a mock-up in JavaScript, and loads nothing from the internet. The
screenshots here are of the preview.

<p align="center"><img src="docs/screenshots/menu.png" alt="The app menu (browser preview)" width="640"></p>

## Security

fyi is locked down from the start: no factory password, no SSH server, an always-on firewall
on installed PCs, and media files checked before they're played.
[docs/SECURITY.md](docs/SECURITY.md) has the latest review: what was fixed and what's still
open. [LAB.md](LAB.md) is the lab notebook, with why each protection exists.

## Layout

```
install.sh  installs fyi on an existing Arch-based system, as its own login session
distro/     the desktop: rootfs/ (scripts and configs), shell/ (panel, app menu,
            notifications), wallpaper/, music/, themes/, iso/ (the PC ISO), the package
            lists, and install-files.sh (puts fyi in place, for both)
desktop/    browser preview
assets/     icons (AppIcon comes from scripts/make-icon.py)
scripts/    the ISO test and the icon generator
docs/       plan, security review, screenshots
LAB.md      the lab notebook: experiments and what we learned
VERSION     the version, for the ISO
```
