# shellcheck shell=bash
# 02 - Base tools and work folders

step_base() {
  msg "Installing base tools"
  apt-get update
  apt_install $(read_list "$REPO_DIR/lists/base.txt")

  install -d "$BUILD_DIR" "$DL_DIR"
  chmod 755 "$BUILD_DIR" "$DL_DIR"
}
