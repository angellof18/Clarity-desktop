# shellcheck shell=bash
# 07 - Essential applications

step_essential_apps() {
  msg "Installing essential applications"
  apt_install $(read_list "$REPO_DIR/lists/essential-apps.txt")
}
