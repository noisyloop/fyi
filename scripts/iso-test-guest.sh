# Run inside fyi by iso-test.py, from a small extra disk, as the fyi user in a
# terminal of the desktop. Results go to the serial port, one per line:
#   CHECK <ok|FAILED> <what>
# and DONE at the end. $1 is live, encrypted or plain.
{ # read whole before it runs, so nothing in it can eat the rest
mode=$1
exec </dev/null
sudo chmod 666 /dev/ttyS0
exec >/dev/ttyS0 2>&1
check() { # check <what> <command...>
    what=$1; shift
    if "$@" >/dev/null 2>&1; then echo "CHECK ok $what"; else echo "CHECK FAILED $what"; fi
}
until_ok() { # until_ok <seconds> <command...>
    end=$(($(date +%s) + $1)); shift
    until "$@" >/dev/null 2>&1; do [ "$(date +%s)" -lt $end ] || return 1; sleep 1; done
}
is() { [ "$1" = "$2" ]; }
state() { nmcli -g GENERAL.STATE device show "$1" | cut -d' ' -f1; }
up() { [ "$(state "$1")" = 100 ]; }

# --- the cable: nothing to set up
cable=$(nmcli -t -f DEVICE,TYPE device | awk -F: '$2 == "ethernet" { print $1; exit }')
check "cable connects by itself" until_ok 60 up "$cable"
check "names can be looked up" until_ok 30 getent hosts archlinux.org
check "the internet answers" until_ok 30 curl -fsI -m 10 https://archlinux.org
check "only NetworkManager runs the network" is "$(systemctl is-active systemd-networkd)" inactive
check "the firewall is on" sudo nft list chain inet fyi input

check "the panel says cable" until_ok 30 sh -c 'fyi-network status | grep -q "^ok.cable$"'

# --- Wi-Fi: two simulated radios, one the router and one this PC. The PC's side
# runs as you, without sudo, as the Network app does.
if [ "$mode" = live ]; then
    sudo modprobe mac80211_hwsim radios=2
    radios() { [ "$(nmcli -t -f TYPE device | grep -cx wifi)" = 2 ]; }
    check "Wi-Fi adapters are found" until_ok 30 radios
    set -- $(nmcli -t -f DEVICE,TYPE device | awk -F: '$2 == "wifi" { print $1 }')
    sudo nmcli connection add type wifi ifname "$1" con-name test-router ssid fyi-test autoconnect no \
        802-11-wireless.mode ap wifi-sec.key-mgmt wpa-psk wifi-sec.psk fyi-test-key \
        ipv4.method manual ipv4.addresses 10.99.0.1/24 ipv6.method disabled
    sudo nmcli connection up test-router
    seen() { nmcli device wifi rescan ifname "$2"; nmcli -t -f SSID device wifi list ifname "$2" | grep -qx "$1"; }
    check "a Wi-Fi network shows up" until_ok 60 seen fyi-test "$2"
    check "a Wi-Fi network can be saved without sudo" \
        nmcli connection add type wifi ifname "$2" con-name test-wifi ssid fyi-test \
        wifi-sec.key-mgmt wpa-psk wifi-sec.psk fyi-test-key \
        ipv4.method manual ipv4.addresses 10.99.0.2/24 ipv6.method disabled
    nmcli connection up test-wifi
    check "Wi-Fi connects" until_ok 60 up "$2"
else
    check "the USB's Wi-Fi network came along" sudo test -s /etc/NetworkManager/system-connections/test-wifi.nmconnection
    check "only root can read its password" \
        is "$(sudo stat -c '%a %U' /etc/NetworkManager/system-connections/test-wifi.nmconnection)" "600 root"
    root=$(findmnt -no SOURCE /)
    case $mode in
    encrypted)
        check "the root is the unlocked disk" is "$root" /dev/mapper/fyi-root
        check "its encryption is LUKS2" sh -c 'sudo cryptsetup status fyi-root | grep -q LUKS2'
        part=$(sudo cryptsetup status fyi-root | awk '$1 == "device:" { print $2 }')
        check "it has a passphrase and a recovery key" \
            is "$(sudo cryptsetup luksDump "$part" | grep -cE '^ +[0-9]+: luks2')" 2
        ;;
    esac
    check "fyi has a password" is "$(passwd -S | cut -d' ' -f2)" P
    check "no first-password prompt left" test ! -e /var/lib/fyi/choose-password
    check "installer not left behind" test ! -e /usr/local/bin/fyi-install
    check "no automatic login" test ! -e /etc/systemd/system/getty@tty1.service.d/autologin.conf
    check "sudo asks for the password" \
        is "$(sudo grep -h NOPASSWD /etc/sudoers.d/wheel | grep -v '^#')" 'fyi ALL=(root) NOPASSWD: /usr/local/lib/fyi/set-password ""'
    check "a kernel update can rebuild the startup files" sudo mkinitcpio -P
fi
fyi-network check
echo DONE
exit 0
}
