# shellcheck shell=bash
# 04 - EFL, Enlightenment and EFL apps, installed from the .deb files in efl-apps.tar.xz

step_efl_debs() {
  msg "Installing EFL, Enlightenment and EFL apps"

  # Extra packages listed by the project (kept from the old build-from-source flow)
  if [ -f "$REPO_DIR/lists/enlightenment-deps.txt" ]; then
    apt_install $(read_list "$REPO_DIR/lists/enlightenment-deps.txt")
  fi

  local tmp debs=() d pkgs need
  tmp="$(mktemp -d "$BUILD_DIR/debs.XXXXXX")"
  tar -xf "$DL_DIR/efl-apps.tar.xz" -C "$tmp" --no-same-owner
  chmod -R u=rwX,go=rX "$tmp"

  mapfile -t debs < <(find "$tmp" -name '*.deb' | sort)
  [ "${#debs[@]}" -gt 0 ] || die "No .deb files found in efl-apps.tar.xz"

  pkgs="$(for d in "${debs[@]}"; do dpkg-deb -f "$d" Package; done)"
  for need in efl enlightenment; do
    grep -qx "$need" <<<"$pkgs" || warn "efl-apps.tar.xz has no package named '$need'"
  done
  echo "Packages: $(echo "$pkgs" | tr '\n' ' ')"

  # One apt call so the .deb files resolve their dependencies on each other
  apt-get install -y "${debs[@]}"
  ldconfig
  rm -rf "$tmp"

  pin_efl
  check_sessions
}

# Keep apt from replacing our EFL with Debian's older packages.
# Written after the install so it cannot get in the way of the local .deb files.
pin_efl() {
  cat > /etc/apt/preferences.d/clarity-no-debian-efl <<'EOF'
Package: libefl* libelementary* libeina* libeet* libevas* libecore* libedje* libeolian* libeldbus* libefreet* libeeze* libemotion* libethumb* libeio* efl* elementary* enlightenment*
Pin: release *
Pin-Priority: -1
EOF
}

# LightDM needs the session files; enlightenment.deb should provide them
check_sessions() {
  local x="$PREFIX/share/xsessions/enlightenment.desktop"
  local w="$PREFIX/share/wayland-sessions/enlightenment-wayland.desktop"
  [ -s "$x" ] || die "enlightenment.deb did not install the X11 session file: $x"
  [ -s "$w" ] || warn "Wayland session file not found (optional): $w"
}
