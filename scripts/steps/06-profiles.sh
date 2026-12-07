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

  # elementary-config/<ProfileName>/  ->  /usr/share/elementary/config/<ProfileName>/
  # (holds the Clarity theme selection of each profile)
  if [ -d "$REPO_DIR/elementary-config" ]; then
    msg "Installing Elementary profile configs"
    copy_profile_dirs "$REPO_DIR/elementary-config" "$ELM_CONFIG_DIR" "Elementary config"
  fi
}

# IBar: lanzadores anclados por defecto.
# Enlightenment los guarda por usuario (~/.e/e/applications/bar/default/.order), no en el perfil,
# y el asistente de primer inicio los regenera desde def-ibar.txt. Aqui se reemplaza esa lista
# por la de Clarity (wizard/def-ibar.txt). Los usuarios nuevos tambien reciben un .order
# inicial desde etc-skel (ver 08-user.sh).
step_ibar_defaults() {
  local src="$REPO_DIR/wizard/def-ibar.txt" dest
  [ -f "$src" ] || { warn "No wizard/def-ibar.txt in the repository; IBar defaults not changed"; return 0; }

  msg "Installing IBar defaults"
  dest="$(find "$PREFIX/lib" -path '*/enlightenment/modules/wizard/def-ibar.txt' 2>/dev/null | head -n1)"
  if [ -z "$dest" ]; then
    warn "Wizard def-ibar.txt not found under $PREFIX/lib (is enlightenment installed?)"
    return 0
  fi
  install -m644 "$src" "$dest"
  echo "IBar defaults installed: $dest"
}
