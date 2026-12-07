#!/bin/bash
# PID 1, as root: give `abc` the host user's uid/gid (Wine refuses a prefix owned by
# another user), make SSH keys (kept in the /config volume), then run the screen,
# sshd, the browser client and the MT5 setup.
set -euo pipefail
groupmod -o -g "${PGID:-1000}" abc
usermod -o -u "${PUID:-1000}" abc
usermod -p '*' abc   # unlocked but passwordless: sshd allows key login only
chown abc:abc /home/abc /config
rm -f /tmp/mt5-ready /tmp/.X1-lock /tmp/.X11-unix/X1
as_abc() { setpriv --reuid abc --regid abc --init-groups env HOME=/home/abc USER=abc "$@"; }

# SSH: host keys and the client key pair are created once and live in the volume.
# Client private key: <volume>/ssh/id_ed25519 (copy it to your PC, then ssh -p 2222 -i it abc@127.0.0.1).
ssh=/config/ssh
as_abc mkdir -p "$ssh"
[ -e "$ssh/ssh_host_ed25519_key" ] || as_abc ssh-keygen -q -t ed25519 -N '' -f "$ssh/ssh_host_ed25519_key"
if [ ! -e "$ssh/id_ed25519" ]; then
    as_abc ssh-keygen -q -t ed25519 -N '' -C mt5-container -f "$ssh/id_ed25519"
    as_abc cp "$ssh/id_ed25519.pub" "$ssh/authorized_keys"
fi
# Extra keys: put more lines in <volume>/ssh/authorized_keys.
/usr/bin/sshd -D -e -p 2222 -h "$ssh/ssh_host_ed25519_key" \
    -o PasswordAuthentication=no -o KbdInteractiveAuthentication=no -o PermitRootLogin=no \
    -o AllowUsers=abc -o AuthorizedKeysFile="$ssh/authorized_keys" -o StrictModes=no \
    -o PidFile=none >>/config/sshd.log 2>&1 &

# Xvnc is the X server and a VNC server in one; only websockify reaches it (-localhost).
as_abc Xvnc :1 -geometry 1280x800 -depth 24 -SecurityTypes None -localhost -rfbport 5901 &
xvnc=$!
as_abc env PYTHONPATH=/opt/websockify python -m websockify --web /opt/novnc 6080 localhost:5901 >/dev/null 2>&1 &
as_abc /opt/mt5/mt5-setup.sh &
# The read-only bridge (hub talks to it over the SSH tunnel). Needs the MT5 MCP token.
if [ -n "${MT5_MCP_TOKEN:-}" ]; then
    as_abc env BRIDGE_STATE_DIR=/config python /opt/mt5/mt5_bridge.py >>/config/bridge.log 2>&1 &
fi
trap 'kill -TERM $xvnc 2>/dev/null' TERM INT
wait "$xvnc"
