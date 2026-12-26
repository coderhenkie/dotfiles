#!/usr/bin/env bash
# ==========================================
# Internet Radio (SomaFM in a windowless mpv)
# ==========================================
# Plays a station from radio/stations.conf in the background: no window, no terminal.
# One station at a time: starting one stops the previous (also a SomaFM mpv started by hand).
# mpv-mpris shows the track in the Polybar media module, where a click pauses it.
#   radio.sh toggle      -> stop the radio, or start the last played station (default: defcon)
#   radio.sh play <id>   -> start or switch to a station
#   radio.sh stop        -> stop the radio
#   radio.sh current     -> print the id of the playing station (nothing when off)
#   radio.sh status      -> icon for the top Polybar (muted when the radio is off)
# Pick a station from a menu: scripts/menu-radio.sh
#
# Usage: radio.sh [toggle|play <id>|stop|current|status|-h|--help]

# No set -e: pgrep/pkill return non-zero when the radio is not running.
set -uo pipefail

# shellcheck source-path=SCRIPTDIR source=lib/common.sh
source "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/lib/common.sh"

STATIONS="$DOTFILES_DIR/radio/stations.conf"
LAST_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/radio-station"
MATCH='^mpv .*somafm\.com/'   # only the radio; other mpv windows are left alone
ICON=$'\U000f0439'            # nf-md-radio

is_running() { pgrep -u "$UID" -f -- "$MATCH" >/dev/null 2>&1; }

current() { pgrep -u "$UID" -af -- "$MATCH" | sed -nE 's#.*somafm\.com/([a-z0-9]+).*#\1#p' | head -n 1; }

stop() {
    pkill -u "$UID" -f -- "$MATCH" 2>/dev/null
    for _ in {1..20}; do is_running || return 0; sleep 0.1; done
}

play() {
    need mpv
    grep -q "^$1|" "$STATIONS" || die "Unknown station: $1 (see $STATIONS)"
    stop
    mkdir -p "$(dirname "$LAST_FILE")"
    echo "$1" > "$LAST_FILE"
    setsid mpv --no-video --no-terminal "https://ice6.somafm.com/$1-128-mp3" >/dev/null 2>&1 </dev/null &
}

case "${1:-toggle}" in
    -h|--help) help_from_header ;;
    current)   current ;;
    stop)      stop ;;
    play)      play "${2:-}" ;;
    toggle)
        if is_running; then
            stop
        else
            last=$(cat "$LAST_FILE" 2>/dev/null) || last=""
            grep -q "^${last:-none}|" "$STATIONS" || last="defcon"
            play "$last"
        fi
        ;;
    status)
        if is_running; then
            echo "$ICON"
        else
            muted=$(awk -F' *= *' '/^muted[[:space:]]*=/ { print $2; exit }' "$THEME_CACHE/polybar.ini" 2>/dev/null || true)
            echo "%{F${muted:--}}$ICON%{F-}"
        fi
        ;;
    *) help_from_header; exit 1 ;;
esac
