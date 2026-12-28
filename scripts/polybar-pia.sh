#!/usr/bin/env bash
# ==========================================
# Polybar PIA VPN Module
# ==========================================
#   no args : print status: shield with lock (accent) when connected, "…" behind it while
#             (dis)connecting, muted open shield when off
#   toggle  : connect / disconnect (left-click). Needs one login in the PIA window; when
#             connecting fails, that window opens
#   open    : open the PIA window: login, region, settings (right-click)
# Prints nothing when PIA is not installed (scripts/install-pia.sh), so the module hides itself.
#
# Usage: polybar-pia.sh [toggle|open|-h|--help]

# No set -e: piactl returns non-zero when the daemon is down or the user is logged out.
set -uo pipefail

# shellcheck source-path=SCRIPTDIR source=lib/common.sh
source "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/lib/common.sh"

case "${1:-}" in
    -h|--help) help_from_header; exit 0 ;;
esac

have piactl || exit 0

ICON_ON=$'\U000F099D'    # nf-md-shield_lock
ICON_OFF=$'\U000F0499'   # nf-md-shield_outline

# `timeout` as well as piactl's own: it waits for the daemon when that is not running
pia() { timeout 6 piactl --timeout 5 "$@"; }
pia_state() { timeout 2 piactl --timeout 1 get connectionstate 2>/dev/null; }

open_client() {
    local client=/opt/piavpn/bin/pia-client missing
    missing=$(ldd "$client" 2>/dev/null | awk '/not found/ { print $1 }' | sort -u | paste -sd' ')
    if [ -n "$missing" ]; then
        notify -a "PIA VPN" -u critical "PIA window cannot start" "Missing: $missing. Run scripts/install-pia.sh in a terminal."
        return
    fi
    setsid env XDG_SESSION_TYPE=X11 "$client" >/dev/null 2>&1 </dev/null 9>&- &
}

case "${1:-}" in
    open) open_client; exit 0 ;;
    toggle)
        single_instance polybar-pia   # ignore double clicks
        case "$(pia_state)" in
            Disconnected|Disconnecting|"")
                # Background mode lets the VPN run without the PIA window being open
                if ! out=$( { pia background enable && pia connect; } 2>&1 ); then
                    notify -a "PIA VPN" -u critical "Could not connect" "$(pango_escape "${out:-The PIA service does not respond.}")"
                    open_client
                fi ;;
            *)
                out=$(pia disconnect 2>&1) \
                    || notify -a "PIA VPN" -u critical "Could not disconnect" "$(pango_escape "${out:-The PIA service does not respond.}")" ;;
        esac
        exit 0 ;;
esac

case "$(pia_state)" in
    Connected)       echo "$ICON_ON" ;;
    Disconnected|"")
        muted=$(awk -F' *= *' '/^muted[[:space:]]*=/ { print $2; exit }' "$THEME_CACHE/polybar.ini" 2>/dev/null || true)
        is_hex_color "$muted" || muted="#646a70"
        echo "%{F$muted}$ICON_OFF%{F-}" ;;
    *)               echo "$ICON_ON …" ;;
esac
