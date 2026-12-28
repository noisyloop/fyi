# ~/.bash_profile
[[ -f ~/.bashrc ]] && . ~/.bashrc

# On the screen (tty1), start the desktop when a display is present.
# Other consoles and SSH stay plain shells.
if [[ -z $WAYLAND_DISPLAY && $(tty) == /dev/tty1 ]]; then
    # On a PC booted through UEFI, the firmware's display (simpledrm, card0)
    # goes away when the real graphics driver takes over, so for a moment
    # there's none: wait for the drivers to settle, then for a display.
    udevadm settle -t 10 2>/dev/null
    for _ in 1 2 3 4 5 6 7 8 9 10; do
        compgen -G '/dev/dri/card*' >/dev/null && break
        sleep 1
    done
    if compgen -G '/dev/dri/card*' >/dev/null; then
        started=$SECONDS
        # Leaving the desktop logs out, so it never leaves an open shell
        # behind. Only a desktop that couldn't start does, to find out why.
        if btw-session || ((SECONDS - started >= 10)); then
            exit
        fi
        unset started
    fi
fi
