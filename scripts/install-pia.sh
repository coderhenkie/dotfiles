#!/usr/bin/env bash
# ==========================================
# Private Internet Access (PIA) VPN client
# ==========================================
# PIA has no apt repository, only a self-extracting installer (.run). Looks up the newest Linux
# version on PIA's download page, downloads it over HTTPS to a private temp file, checks the
# archive (makeself --check) and runs it. The installer asks for sudo itself; it puts PIA in
# /opt/piavpn, the piavpn systemd service, `piactl` in /usr/local/bin and a launcher for Rofi.
# Skipped when PIA is already installed: the client reports its own updates (--force reinstalls).
# Run by setup.sh; the Polybar button is scripts/polybar-pia.sh.
#
# The check only catches a corrupt or truncated download: PIA publishes no separate checksum.
#
# Usage: install-pia.sh [--force|-h|--help]
set -euo pipefail

# shellcheck source-path=SCRIPTDIR source=lib/common.sh
source "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/lib/common.sh"

FORCE=0
case "${1:-}" in
    -h|--help) help_from_header; exit 0 ;;
    --force)   FORCE=1 ;;
    "")        ;;
    *)         die "Unknown option: $1 (see --help)" ;;
esac

# The PIA window needs libOpenGL.so.0, which PIA's installer does not add (without it only the
# service works and the window never opens). Checked on every run, also when PIA is already there.
if ! /usr/sbin/ldconfig -p | grep 'libOpenGL\.so\.0' >/dev/null; then
    log "Installing libopengl0 (needed by the PIA window)..."
    sudo apt-get install -y libopengl0 || die "PIA: libopengl0 could not be installed."
fi

if [ "$FORCE" = 0 ] && [ -x /opt/piavpn/bin/piactl ]; then
    ok "PIA $(cat /opt/piavpn/share/version.txt 2>/dev/null || true) is already installed (updates itself): skipping."
    exit 0
fi

need curl sudo
[ "$(uname -m)" = x86_64 ] || die "PIA: this script only installs the x86_64 build (found $(uname -m))."
[ "$EUID" -ne 0 ] || die "PIA: run this as your normal user; the installer asks for sudo itself."

PAGE="https://www.privateinternetaccess.com/download/linux-vpn"
BASE="https://installers.privateinternetaccess.com/download"
file=$(curl -fsSL --max-time 30 --retry 2 "$PAGE" \
    | grep -oE 'pia-linux-[0-9]+(\.[0-9]+)+-[0-9]+\.run' | sort -uV | tail -n 1) || file=""
[ -n "$file" ] || die "PIA: could not find the Linux installer on $PAGE."

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
log "Downloading $file..."
curl -fL --retry 2 --connect-timeout 20 --max-time 1800 --speed-limit 1024 --speed-time 60 \
    --progress-bar -o "$tmp/pia.run" "$BASE/$file" || die "PIA: download failed ($BASE/$file)."
sh "$tmp/pia.run" --check >/dev/null || die "PIA: the downloaded installer is damaged; not run."

# --nox11: stay in this terminal instead of opening an xterm
sh "$tmp/pia.run" --nox11 -- --systemd || die "PIA: the installer failed."
[ -x /opt/piavpn/bin/piactl ] || die "PIA: the installer finished, but piactl is missing."

# Give the new launcher its themed Rofi icon right away (same color as theme.d/04-rofi.sh: ACCENT_SOFT)
color=$(awk -F' *= *' '/^secondary[[:space:]]*=/ { print $2; exit }' "$THEME_CACHE/polybar.ini" 2>/dev/null || true)
if is_hex_color "$color"; then
    try "Theming the PIA icon" bash "$DOTFILES_DIR/scripts/rofi-icons.sh" "$color"
fi
ok "PIA installed. Log in once in the PIA window; after that the shield in the bottom bar toggles the VPN."
