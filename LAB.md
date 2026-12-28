# btw lab

**The lab notebook: what we tried, what broke, how we found out why, and what it taught us.**

This isn't the place to report a bug or a vulnerability; open an issue for that. It's
the record of the fundamentals we learned building btw: an
Arch Linux ISO, a desktop that sits politely inside someone else's desktop, and a music
player. A lot of it was reverse engineering: reading a log,
a cgroup or a file's first bytes until the system told us how it
really works.

We build in the spirit of this year's DEF CON theme, the **age of experimentation**: try
things, have fun, vibe a little, but find out *why* before moving on. Speed is fine.
Not knowing what something does is not. So btw is safe from the start: the first
version of each piece shipped locked down, and nothing was "made secure later".

Each experiment has the same five parts:

- **Tried:** what we expected to work.
- **Saw:** what actually happened.
- **Dug in:** how we found the real cause.
- **Changed:** what btw does now, and where.
- **Fundamental:** the lesson that applies to the next project.

---

## The fundamentals, in short

1. **Trust a key, not a connection.** Pin what you verify (a full fingerprint, a
   checksum file) and an untrusted mirror or plain HTTP can't hurt you.
2. **No shared secrets ship.** No factory password, no default SSH, no open ports.
   The user chooses the one secret, once.
3. **Default deny, then open one hole on purpose.** Firewalls, sudo rules and parser
   options all list what's allowed, not what's forbidden.
4. **Content, not names.** A file's extension is a suggestion; its bytes decide what
   parses it. Check what a file *is* before handing it to a big parser.
5. **Only touch what you started.** Kill your own PIDs, not process names; own your
   own config dir, not `~/.config`; claim a D-Bus name only when it's yours to claim.
6. **Least privilege is precise.** A sudo rule names one command *and* its arguments.
7. **A password only protects a boundary; know which one.** sudo's password stops a
   program running as you from becoming root by itself, so btw asks for one everywhere.
8. **Text from outside is data.** A window title, a song's tag or a notification is shown
   as plain text, never as markup.
9. **Be loud when something fails.** A silent failure looks like success or a crash,
   and either one gets "fixed" the wrong way.
10. **Read the actual error.** Most of the fixes below came from reading one log line
    carefully instead of guessing.

---

## Supply chain: getting the bits safely

### pacman's download sandbox inside Docker
- **Saw:** `restricting filesystem access failed because the Landlock ruleset could not
  be applied: Operation not permitted`. pacman 7 sandboxes downloads with Landlock and a
  separate `alpm` user, and a container isn't always allowed to set that up.
- **Changed:** `DisableSandbox` in the builder's pacman.conf, and only there: the
  ISO's own pacman keeps its sandbox. Package signatures are still checked.
- **Fundamental:** when you must turn a protection off, turn off the smallest one, for
  the shortest time, and keep the check that matters (signatures) on. Write down why.

---

## Locked down from the first boot

### No factory password
- **Tried:** the first images had user `btw`, password `btw`, like many images.
- **Saw:** a password everyone knows is a password nobody has. Anything that could reach
  a login or `sudo` could use it.
- **Changed:** the account starts with no password. The welcome terminal on the live USB's own
  screen asks you to choose one, through `/usr/local/lib/btw/set-password`. sudo allows
  that one script without a password (`/etc/sudoers.d/wheel`) **with no arguments**
  (the trailing `""`), and the script itself refuses to run once
  `/var/lib/btw/choose-password` is gone. Order matters in sudoers: the last match wins,
  so the rule sits after the `%wheel` line.
- **Fundamental:** first-run secrets are chosen by the user, once, through a door that
  closes behind them.

### No SSH server
- **Changed:** `sshd` is installed but not enabled. If you turn it on, it takes keys
  only: `PasswordAuthentication no`, `KbdInteractiveAuthentication no`,
  `PermitRootLogin no` (`/etc/ssh/sshd_config.d/10-btw.conf`).
- **Fundamental:** ship services off. Make turning them on a deliberate act that
  already has safe settings waiting.

### An always-on firewall
- **Changed:** on a PC, `/etc/nftables.conf` drops everything inbound and forwards nothing.
  Holes go in `/etc/nftables.d/*.input.nft`, so you never edit the base rules.
- **Dug in:** the honest limit: root can turn the firewall off.
- **Fundamental:** know which layer contains which attacker, and write it down.

### The ISO test checks the lockdown, not just the boot
- **Changed:** `scripts/iso-test.py` checks that the installed system has a password, no
  automatic login, no sudo without a password and no shipped pacman keys.
- **Fundamental:** security settings are features, so test them like features.

---

## Living inside someone else's desktop

btw can run in a window inside any desktop. Most of what we learned here is
about blast radius: a guest must not break the host.

### `pkill waybar` would have killed the other desktop's bar
- **Tried:** stop btw's bar by name.
- **Saw:** that also matches the user's own waybar and mako.
- **Changed:** `btw-bar` records each program it starts in a pid file per Sway instance,
  and before killing a PID it reads `/proc/<pid>/cmdline` to check it's still btw's
  (PIDs get reused).
- **Fundamental:** act on what you started, verified, never on a name.

### Never read or write `~/.config`
- **Changed:** btw keeps its configs in `/usr/share/btw/config` and passes them to each
  program (`sway --config`, `waybar -c`, `mako --config`, …). `install.sh --uninstall`
  removes exactly the files in `/usr/share/btw/installed-files`, and leaves packages alone.
- **Fundamental:** an installer should be able to say every file it touched, and take
  all of them back.

### btw's window told the whole login that the desktop was Sway
- **Saw:** inside another desktop, apps started hiding and new windows opened in btw.
- **Dug in:** Arch's `/etc/sway/config.d/50-systemd-user.conf` exports btw's display to
  the whole systemd user session.
- **Changed:** the window config leaves that include out.
- **Fundamental:** read what your dependencies do on startup. Defaults are written for
  the common case, not for yours.

### btw could steal every notification on the desktop
- **Saw:** if btw opened while the outer desktop's notification server was restarting,
  btw took `org.freedesktop.Notifications`, and every notification went into btw's
  window until it closed.
- **Changed:** in window mode `btw-session` sets `BTW_IN_WINDOW=1`, and neither the btw
  shell nor mako starts a server.
- **Fundamental:** a shared bus name is first-come, first-served. Don't race for names
  that belong to someone else.

### Killed with signal 9 before the window appeared
- **Dug in:** the log recorded how Sway ended and which cgroup it started in. App
  launchers run each app in a systemd unit and clean it up; btw, as their child, was
  cleaned up with them.
- **Changed:** `btw-session` hands btw to the user's systemd as its own transient service
  (`systemd-run --user --collect`).
- **Fundamental:** log *how* a process died (exit code or signal) and *where* it lived.
  It turns a mystery into one line.

---

## Untrusted input

### A song is untrusted input
- **Tried:** give Qt's player whatever file is in `~/Music`.
- **Dug in:** a deliberately broken file is the usual way into a media player, and FFmpeg
  picks its demuxer from a file's **contents**, not its name. An HLS playlist renamed
  `.mp3` would make the player fetch URLs and open other files.
- **Changed:** every song goes through `ffprobe` first with
  `-protocol_whitelist file -format_whitelist mp3,flac,ogg,mov,wav,aiff,aac`
  (`distro/music/music.qml`, `safeInput`), and the waveform's ffmpeg gets the same rules.
  Only a file that passes reaches Qt, which can't take those options itself. We dropped
  `.mka` (a container for anything). Tested with an HLS playlist named `.mp3`, a Matroska
  file named `.ogg` and a text file named `.wav`: all skipped.
- **Fundamental:** when a big parser can't be configured safely, put a small, strict gate
  in front of it, with an allowlist, and test it with lies.

### A window title is untrusted input
- **Tried:** show window titles, song tags and notifications in Qt's `Text`.
- **Dug in:** `Text` guesses the format by default. Anything that looks like markup is
  rendered as markup, and `<img src="http://…">` in it is fetched. A web page chooses its
  window's title, so a page could make the panel load a picture from anywhere.
- **Changed:** `textFormat: Text.PlainText` wherever the text isn't ours, and notification
  pictures load only from local files, icon names or the app itself (`distro/shell/`).
- **Fundamental:** turn off format guessing for text you didn't write.

### Desktop entries are commands
- **Changed:** `btw-launch` drops `.desktop` field codes (`%f`, `%U`, …) so the menu opens
  apps without file arguments, and Music registers no file types, so it never becomes
  another desktop's default player.
- **Fundamental:** don't register for more than you handle.

---

## Reverse engineering the platform

Not every lesson is a security fix, but each made us better at finding the real cause.

| Symptom | What it really was | How we found it |
|---|---|---|
| Music played silence on a 24-channel interface | Qt's PipeWire output used the sink's AUX0–AUX23 layout and wrote nothing | Compared with apps that worked; routed through PipeWire's PulseAudio service as plain stereo |
| The shell broke during an update | Quickshell hot-reloaded while files were replaced one by one | Turned off file watching for installed files |
| Fractals always thought there was a GPU | `GraphicsInfo` asked on an object that isn't in a window | Asked the page instead |
| A themed config silently didn't apply | foot 1.28 renamed `[colors]` to `[colors-dark]` | Read foot's own warning |

---

## Open edges

The trade-offs we know about and chose for now. Revisit them before each release.
They're in [docs/SECURITY.md](docs/SECURITY.md), with what the last review fixed.

---

## Adding to the lab (here and in every project)

Every project gets a `LAB.md` like this one and a link to it from its README. Add an
entry when you learn something you'd want to know at the start of the next project:
a protection you had to turn off, a default you changed, a failure you only understood
after digging. Keep it short and true, link the file, and if it's a trade-off rather
than a fix, put it in `docs/SECURITY.md`.

```markdown
### <What happened, in a few words>
- **Tried:** <what we expected to work>
- **Saw:** <the actual error or behaviour, quoted if you have it>
- **Dug in:** <how we found the real cause>
- **Changed:** <what the project does now, and in which file>
- **Fundamental:** <the lesson for the next project>
```
