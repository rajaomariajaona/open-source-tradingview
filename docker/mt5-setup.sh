#!/bin/bash
# Started by entrypoint.sh as abc on every container start. Install logic after gmag11/MetaTrader5-Docker
# Metatrader/start.sh (MIT). Also starts the terminal and restarts it if it exits.
exec >>/config/mt5-setup.log 2>&1
echo "== $(date -u +%FT%TZ) setup"

export WINEPREFIX=/config/.wine WINEDEBUG=-all
# No .NET or HTML engine: MT5 needs neither, and their install prompts block wineboot.
export WINEDLLOVERRIDES="mscoree=,mshtml="
MT5="$WINEPREFIX/drive_c/Program Files/MetaTrader 5"
TERM_RE='MetaTrader 5[/\][t]erminal64[.]exe'

fail() { echo "FAILED: $*"; exit 1; }

# Wait for the X server.
for _ in $(seq 50); do [ -e /tmp/.X11-unix/X1 ] && break; sleep 0.2; done

if [ ! -e "$MT5/terminal64.exe" ]; then
    echo "installing MetaTrader 5"
    winecfg -v win10 </dev/null
    wine /opt/mt5/mt5setup.exe /auto </dev/null &
    for _ in $(seq 900); do [ -e "$MT5/terminal64.exe" ] && break; sleep 1; done
    [ -e "$MT5/terminal64.exe" ] || fail "terminal64.exe not installed after 15 min"
    # The installer auto-launches the terminal; stop it once the installer is done.
    sleep 20
    wine taskkill /IM terminal64.exe </dev/null || true
    sleep 5
    pkill -if "$TERM_RE" || true
    wait
fi

# MT5's MCP server (Tools > Options > MCP, port 22346) listens on 127.0.0.1 only: re-export it.
socat TCP-LISTEN:22347,fork,reuseaddr,bind=0.0.0.0 TCP:127.0.0.1:22346 &
# Terminal on the noVNC screen; restarted if it exits.
(while :; do wine "$MT5/terminal64.exe" </dev/null >/dev/null 2>&1; sleep 5; done) &
touch /tmp/mt5-ready
echo "ready"
wait
