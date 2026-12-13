# shellcheck shell=bash
# 06 - Desktop profiles (Clarity-default, Clarity-tiling, ...)

# Copy each subfolder of SRC (a whole profile folder, every file) into DEST/<subfolder>/
copy_profile_dirs() { # SRC_DIR DEST_DIR LABEL
  local src="$1" dest="$2" label="$3" d name
  for d in "$src"/*/; do
    [ -d "$d" ] || continue
    name="$(basename "$d")"
    install -d -m755 "$dest/$name"
    cp -a --no-preserve=ownership "$d." "$dest/$name/"
    find "$dest/$name" -type d -exec chmod 755 {} +
    find "$dest/$name" -type f -exec chmod 644 {} +
    echo "$label installed: $name"
  done
}

# Install a top-level profile.cfg (an eet file that holds only the profile name)
install_profile_cfg() { # SRC DEST
  if [ -f "$1" ]; then
    install -Dm644 "$1" "$2"
    echo "profile.cfg installed: $2"
  else
    warn "Not found: ${1#"$REPO_DIR"/} (no default profile will be selected there)"
  fi
}

step_profiles() {
  msg "Installing desktop profiles"

  # profiles/<ProfileName>/  ->  /usr/share/enlightenment/data/config/<ProfileName>/
  copy_profile_dirs "$REPO_DIR/profiles" "$E_CONFIG_DIR" "Profile"

  # profiles/profile.cfg  ->  .../data/config/profile.cfg
  # Names the profile Enlightenment loads on first start (without it E falls back to "default")
  install_profile_cfg "$REPO_DIR/profiles/profile.cfg" "$E_CONFIG_DIR/profile.cfg"

  # elementary-config/<ProfileName>/  ->  /usr/share/elementary/config/<ProfileName>/
  # (holds the Clarity theme selection of each profile)
  if [ -d "$REPO_DIR/elementary-config" ]; then
    msg "Installing Elementary profile configs"
    copy_profile_dirs "$REPO_DIR/elementary-config" "$ELM_CONFIG_DIR" "Elementary config"

    # elementary-config/profile.cfg  ->  /usr/share/elementary/config/profile.cfg
    install_profile_cfg "$REPO_DIR/elementary-config/profile.cfg" "$ELM_CONFIG_DIR/profile.cfg"
  fi
}
