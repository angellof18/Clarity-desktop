# shellcheck shell=bash
# 03 - Download and verify the release assets

step_download() {
  msg "Downloading and verifying release assets"
  local f
  for f in "${THEME_FILES[@]}"; do
    download "$THEME_BASE/$f" "$DL_DIR/$f"
    verify_asset "$DL_DIR/$f"
  done
  for f in "${BUNDLE_FILES[@]}"; do
    download "$DESKTOP_BASE/$f" "$DL_DIR/$f"
    verify_asset "$DL_DIR/$f"
  done
}
