# shellcheck shell=bash
# 05 - Themes, GTK theme and icons, wallpapers

step_themes() {
  msg "Installing Clarity themes"
  local f
  for f in "${THEME_FILES[@]}"; do
    install -Dm644 "$DL_DIR/$f" "$ELM_THEMES_DIR/$f"
  done
}

step_gtk_icons() {
  msg "Installing GTK themes and icons"
  install_bundle themes "$PREFIX/share/themes"
  install_bundle icons  "$PREFIX/share/icons"
}

step_wallpapers() {
  [ -d "$REPO_DIR/wallpapers" ] || return 0
  msg "Installing wallpapers"
  install -d "$WALLPAPERS_DIR"
  cp -a --no-preserve=ownership "$REPO_DIR/wallpapers/." "$WALLPAPERS_DIR/"
  chmod -R u=rwX,go=rX "$WALLPAPERS_DIR"
}
