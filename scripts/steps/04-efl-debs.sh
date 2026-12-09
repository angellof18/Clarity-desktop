# shellcheck shell=bash
# 04 - EFL, Enlightenment and EFL apps, installed from the .deb files in the bundles listed in DEB_BUNDLES
#      (efl-core.tar.xz, enlightenment.tar.xz, efl-apps.tar.xz)

step_efl_debs() {
  msg "Installing EFL, Enlightenment and EFL apps"

  # Extra packages listed by the project (kept from the old build-from-source flow)
  if [ -f "$REPO_DIR/lists/enlightenment-deps.txt" ]; then
    apt_install $(read_list "$REPO_DIR/lists/enlightenment-deps.txt")
  fi

  local tmp bundle dir d need found=() debs=() owners="" pkgs dups
  tmp="$(mktemp -d "$BUILD_DIR/debs.XXXXXX")"

  # Extract every bundle into its own folder and collect its .deb files
  for bundle in "${DEB_BUNDLES[@]}"; do
    dir="$tmp/${bundle%.tar.xz}"
    mkdir -p "$dir"
    tar -xf "$DL_DIR/$bundle" -C "$dir" --no-same-owner
    chmod -R u=rwX,go=rX "$dir"

    mapfile -t found < <(find "$dir" -name '*.deb' | sort)
    [ "${#found[@]}" -gt 0 ] || die "No .deb files found in $bundle"

    echo "$bundle:"
    for d in "${found[@]}"; do
      echo "  $(dpkg-deb -f "$d" Package) $(dpkg-deb -f "$d" Version)"
      owners+="$(dpkg-deb -f "$d" Package) $bundle"$'\n'
    done
    debs+=("${found[@]}")
  done

  # The same package in two bundles (for example an old efl-apps.tar.xz that still has efl)
  # would make apt install two versions of it: stop with a clear message instead.
  dups="$(printf '%s' "$owners" | awk '{n[$1]++; b[$1]=b[$1] " " $2} END {for (p in n) if (n[p]>1) print p ":" b[p]}')"
  [ -z "$dups" ] || die "Package(s) found in more than one bundle:
$dups"

  pkgs="$(printf '%s' "$owners" | awk '{print $1}')"
  for need in efl enlightenment; do
    grep -qx "$need" <<<"$pkgs" || warn "No package named '$need' in the .deb bundles"
  done

  # One apt call so the .deb files resolve their dependencies on each other
  apt-get install -y "${debs[@]}"
  ldconfig
  rm -rf "$tmp"

  pin_efl
  check_sessions
}

# Keep apt from replacing our packages with Debian's. Written after the install so it
# cannot get in the way of the local .deb files.
# The apps are listed by exact name: a glob such as rage* would also match unrelated
# Debian packages (ragel).
pin_efl() {
  cat > /etc/apt/preferences.d/clarity-no-debian-efl <<'EOF'
Package: libefl* libelementary* libeina* libeet* libevas* libecore* libedje* libeolian* libeldbus* libefreet* libeeze* libemotion* libethumb* libeio* efl* elementary* enlightenment*
Pin: release *
Pin-Priority: -1

Package: terminology terminology-data ephoto ecrire evisum rage entice equate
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
