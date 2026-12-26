#!/usr/bin/env bash
# ==========================================
# Radio Menu (Rofi)
# ==========================================
# Pick a SomaFM station (radio/stations.conf); it plays in the background via scripts/radio.sh.
# While the radio is on, the first row stops it and the playing station is checked.
# In Rofi's app launcher as "mpv-radio"; also right-click on the radio icon in the top Polybar.
#
# Usage: menu-radio.sh [-h|--help]

# No set -e: rofi returns non-zero when cancelled with Esc.
set -uo pipefail

# shellcheck source-path=SCRIPTDIR source=lib/common.sh
source "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/lib/common.sh"

case "${1:-}" in
    -h|--help) help_from_header; exit 0 ;;
esac

need rofi mpv

RADIO="$DOTFILES_DIR/scripts/radio.sh"
ICON_STOP=$'\U000F04DB'     # nf-md-stop
ICON_STATION=$'\U000F0439'  # nf-md-radio
ICON_PLAYING=$'\U000F012C'  # nf-md-check

rows=() ids=()
current=$("$RADIO" current)
[ -n "$current" ] && { rows+=("$ICON_STOP  Stop radio"); ids+=(stop); }

while IFS='|' read -r id name description; do
    [[ -z "$id" || "$id" == \#* ]] && continue
    icon="$ICON_STATION"
    [ "$id" = "$current" ] && icon="$ICON_PLAYING"
    printf -v row '%s  %-26s %s' "$icon" "$name" "$description"
    rows+=("$row"); ids+=("$id")
done < "$DOTFILES_DIR/radio/stations.conf"

idx=$(printf '%s\n' "${rows[@]}" | rofi -dmenu -i -no-custom -format i -p "Radio" \
    -theme-str 'window { width: 45%; } listview { lines: 14; }') || exit 0
[ -n "$idx" ] || exit 0

case "${ids[$idx]}" in
    stop) "$RADIO" stop ;;
    *)    "$RADIO" play "${ids[$idx]}" ;;
esac
