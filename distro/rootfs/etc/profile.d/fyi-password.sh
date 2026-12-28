# The desktop's welcome terminal asks for a password on a new fyi. Without
# the desktop (a text console, or a screen the desktop couldn't
# start on), say how.
if [ -e /var/lib/fyi/choose-password ] && [ -z "${WAYLAND_DISPLAY:-}" ]; then
    echo "fyi has no password yet. Choose one: sudo /usr/local/lib/fyi/set-password"
fi
