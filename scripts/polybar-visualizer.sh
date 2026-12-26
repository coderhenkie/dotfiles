#!/usr/bin/env bash
# ==========================================
# Polybar Music Visualizer Module
# ==========================================
# Small bars next to the song title that move with the music (cava, settings in polybar/cava.conf).
# Only runs while an MPRIS player is playing: paused or stopped = no bars and no cava process.
# Colors come from the theme (Polybar module "visualizer").
#
# Usage: polybar-visualizer.sh [-h|--help]

# No set -e: playerctl returns non-zero when no MPRIS player is active.
set -uo pipefail

# shellcheck source-path=SCRIPTDIR source=lib/common.sh
source "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/lib/common.sh"

case "${1:-}" in
    -h|--help) help_from_header; exit 0 ;;
esac

CONFIG="$DOTFILES_DIR/polybar/cava.conf"
CHECK_FRAMES=30   # look at the player status every 30 frames (2 seconds at 15 fps)
cava_pid=""

stop_cava() {
    [ -n "$cava_pid" ] || return 0
    kill "$cava_pid" 2>/dev/null
    cava_pid=""
}
trap stop_cava EXIT
trap 'exit 0' TERM INT HUP PIPE

is_playing() { playerctl -a status 2>/dev/null | grep -qx Playing; }

# cava prints one line per frame, like "0;3;7;1;": turn the levels into block characters
visualize() {
    local fd line last="" n=0
    exec {fd}< <(exec cava -p "$CONFIG" 2>/dev/null)
    cava_pid=$!
    while IFS= read -r -t 5 -u "$fd" line; do
        n=$((n + 1))
        if [ "$n" -ge "$CHECK_FRAMES" ]; then
            n=0
            is_playing || break
        fi
        [ "$line" = "$last" ] && continue   # nothing moved: no redraw
        last="$line"
        line=${line//;/}
        line=${line//0/▁}; line=${line//1/▂}; line=${line//2/▃}; line=${line//3/▄}
        line=${line//4/▅}; line=${line//5/▆}; line=${line//6/▇}; line=${line//7/█}
        echo "$line"
    done
    stop_cava
    exec {fd}<&-
    echo ""
}

echo ""
while true; do
    if have cava && have playerctl && is_playing; then visualize; fi
    sleep 2
done
