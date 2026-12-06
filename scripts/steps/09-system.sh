# shellcheck shell=bash
# 09 - NetworkManager and cleanup

# Let NetworkManager manage the interfaces
step_network() {
  msg "Configuring NetworkManager"
  local ifaces=/etc/network/interfaces
  if [ -f "$ifaces" ] && [ ! -f "$ifaces.bak-clarity" ]; then
    cp -a "$ifaces" "$ifaces.bak-clarity"
    # Comment out everything except the loopback ('lo'); NetworkManager ignores listed interfaces
    awk '
      /^[[:space:]]*(auto|allow-[a-z-]+|iface)[[:space:]]+/ { split($0,a," "); st = (a[2]=="lo") ? 0 : 1 }
      /^[[:space:]]*source/ { st = 0 }
      { if (st && $0 !~ /^[[:space:]]*#/ && $0 !~ /^[[:space:]]*$/) print "#" $0; else print $0 }
    ' "$ifaces.bak-clarity" > "$ifaces"
    echo "Backup saved: $ifaces.bak-clarity"
  fi
  systemctl enable NetworkManager >/dev/null 2>&1 || true
}

step_cleanup() {
  msg "Cleaning up"
  rm -rf "$BUILD_DIR"
}
