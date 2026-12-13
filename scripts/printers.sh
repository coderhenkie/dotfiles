#!/usr/bin/env bash
# ==========================================
# Printers: find network/USB printers and add them (driverless IPP Everywhere)
# ==========================================
# Searches the network (mDNS/DNS-SD via avahi) and USB (ipp-usb) for printers that print without
# a driver, and shows which ones are already set up in CUPS. Usually nothing needs to be added:
# cups-browsed creates a queue for every printer it finds on its own. Use --add when one does not
# show up, or when you want a permanent queue.
# Printers are added by their DNS-SD name (dnssd://...), never by IP address, so they keep
# working after network changes (new router, other subnet, DHCP).
#
#   printers.sh          list found printers and the configured queues
#   printers.sh --add    pick a found printer and add it as a queue (asks for sudo)

set -uo pipefail

# shellcheck source-path=SCRIPTDIR source=lib/common.sh
source "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/lib/common.sh"

case "${1:-}" in
    -h|--help) help_from_header; exit 0 ;;
    ""|--add) ;;
    *) die "Unknown option: $1 (see --help)" ;;
esac

need driverless lpstat

log "Searching the network and USB for printers (a few seconds)..."
# driverless prints one dnssd:// URI per printer that supports IPP Everywhere / AirPrint
mapfile -t URIS < <(timeout 20 driverless 2>/dev/null | sort -u)

# name_of <uri>: the human name in a dnssd URI ("Canon TS3700 series")
name_of() {
    local n=${1#*://}
    n=${n%%._ipp*}
    printf '%b' "${n//%/\\x}"
}

if [ ${#URIS[@]} -eq 0 ]; then
    warn "No printers found. Is the printer on and on the same network? (USB: is ipp-usb running?)"
else
    for i in "${!URIS[@]}"; do
        printf '    %d) %s\n' "$((i + 1))" "$(name_of "${URIS[$i]}")"
    done
fi

echo
log "Configured printers (CUPS):"
lpstat -v 2>/dev/null | sed 's/^device for /    /' || echo "    (none)"
default=$(lpstat -d 2>/dev/null | sed -n 's/.*destination: //p')
[ -n "$default" ] && echo "    default: $default"

[ "${1:-}" = "--add" ] || exit 0
[ ${#URIS[@]} -gt 0 ] || exit 1

printf 'Which printer should be added? [1-%d]: ' "${#URIS[@]}"
IFS= read -r answer || exit 1
[[ "$answer" =~ ^[0-9]+$ ]] && [ "$answer" -ge 1 ] && [ "$answer" -le ${#URIS[@]} ] || die "Invalid choice: $answer"

uri=${URIS[$((answer - 1))]}
# CUPS queue names: letters, digits, - and _ only
queue=$(name_of "$uri" | tr -c 'A-Za-z0-9_-' '_' | sed 's/_*$//')

sudo lpadmin -p "$queue" -v "$uri" -m everywhere -E || die "Adding $queue failed."
ok "Added printer '$queue'."
if [ -z "$default" ]; then
    lpoptions -d "$queue" >/dev/null && ok "Set as default printer."
fi
