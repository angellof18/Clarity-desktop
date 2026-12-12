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

step_profiles() {
  msg "Installing desktop profiles"

  # profiles/<ProfileName>/  ->  /usr/share/enlightenment/data/config/<ProfileName>/
  copy_profile_dirs "$REPO_DIR/profiles" "$E_CONFIG_DIR" "Profile"

  # Optional: profile.cfg selects the default profile
  #if [ -f "$REPO_DIR/profiles/profile.cfg" ]; then
  #  install -m644 "$REPO_DIR/profiles/profile.cfg" "$E_CONFIG_DIR/profile.cfg"
  #  echo "Default profile set (profile.cfg)"
  #fi

  # elementary-config/<ProfileName>/  ->  /usr/share/elementary/config/<ProfileName>/
  # (holds the Clarity theme selection of each profile)
  if [ -d "$REPO_DIR/elementary-config" ]; then
    msg "Installing Elementary profile configs"
    copy_profile_dirs "$REPO_DIR/elementary-config" "$ELM_CONFIG_DIR" "Elementary config"

    # Optional: profile.cfg selects the default Elementary profile
    #if [ -f "$REPO_DIR/elementary-config/profile.cfg" ]; then
    #  install -m644 "$REPO_DIR/elementary-config/profile.cfg" "$ELM_CONFIG_DIR/profile.cfg"
    #  echo "Default Elementary profile set (profile.cfg)"
    #fi
  fi
}
