# shellcheck shell=bash disable=SC2154  # variables come from setup.sh and the earlier parts
# setup.d/85-printing.sh: part of setup.sh, sourced in order in the same shell (not run on its own)
# ==========================================
# 8.7 Printing (driverless: network + USB)
# ==========================================
# cups: print system                    cups-browsed: adds a queue for every printer found on the network
# cups-filters(-core-drivers): IPP Everywhere / AirPrint, no vendor drivers needed
# ipp-usb: USB printers work driverless   avahi-daemon + libnss-mdns: find printers and resolve *.local names
# No printer is configured here: they are found by name (DNS-SD), so network changes don't break them.
# Check or add one with scripts/printers.sh (--add).
log "Installing printing support (CUPS, driverless network & USB printers)..."
sudo nala install -y cups cups-browsed cups-filters cups-filters-core-drivers ipp-usb avahi-daemon libnss-mdns

for svc in cups cups-browsed avahi-daemon; do
    sudo systemctl enable --now "$svc" >/dev/null 2>&1 || warn "$svc could not be enabled (continuing setup)."
done
