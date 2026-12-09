#!/usr/bin/env bash
# =============================================================================
#  Clarity Desktop installer
#
#  Turns a minimal Debian 13 (amd64) into an Enlightenment desktop with the
#  Clarity theme. EFL, Enlightenment and the EFL apps are installed from the
#  prebuilt .deb packages shipped in the release assets efl-core.tar.xz,
#  enlightenment.tar.xz and efl-apps.tar.xz.
#
#  This file only wires things together. The work lives in scripts/:
#      scripts/config.sh   versions, URLs, paths
#      scripts/lib.sh      shared helper functions
#      scripts/steps/*.sh  one file per installation stage, run in order
#
#  Usage (run from the cloned repository, as root):
#      su -c "./install-clarity.sh [options]"
#      sudo ./install-clarity.sh [options]
# =============================================================================
set -Eeuo pipefail

# su without "-" keeps a PATH that lacks /usr/sbin (runuser, ldconfig, ...)
export PATH="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:$PATH"

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPTS_DIR="$REPO_DIR/scripts"

[ -d "$SCRIPTS_DIR" ] || { echo "[error] Missing scripts/ next to install-clarity.sh" >&2; exit 1; }

# shellcheck source=scripts/config.sh
. "$SCRIPTS_DIR/config.sh"
# shellcheck source=scripts/lib.sh
. "$SCRIPTS_DIR/lib.sh"
for step_file in "$SCRIPTS_DIR"/steps/*.sh; do
  # shellcheck disable=SC1090
  . "$step_file"
done

usage() {
  cat <<'EOF'
Usage: install-clarity.sh [options]

Options:
  -u, --user NAME       User to set up (default: first normal user)
      --overwrite-user-files
                        Replace files the user already has from etc-skel/ (launchers, ...);
                        the old ones are saved as *.clarity-bak
      --skip-checksums  Do not verify SHA256SUMS of the release assets (not recommended)
  -h, --help            Show this help
EOF
}

TARGET_USER=""
SKIP_CHECKSUMS=0
OVERWRITE_USER_FILES=0
while [ $# -gt 0 ]; do
  case "$1" in
    -u|--user)         [ $# -ge 2 ] || die "Option $1 needs a value"; TARGET_USER="$2"; shift 2 ;;
    --overwrite-user-files) OVERWRITE_USER_FILES=1; shift ;;
    --skip-checksums)  SKIP_CHECKSUMS=1; shift ;;
    -h|--help)         usage; exit 0 ;;
    *)                 die "Unknown option: $1 (use --help)" ;;
  esac
done

main() {
  require_root
  setup_logging
  export DEBIAN_FRONTEND=noninteractive

  step_preflight        # 01  system checks, target user
  step_base             # 02  base tools, work folders
  step_download         # 03  download and verify release assets
  step_efl_debs         # 04  EFL + Enlightenment + apps (.deb bundles)
  step_themes           # 05  Clarity themes for Enlightenment
  step_gtk_icons        # 05  GTK themes and icons
  step_wallpapers       # 05  wallpapers
  step_profiles         # 06  Enlightenment / Elementary profiles
  step_essential_apps   # 07  essential applications
  step_user_files       # 08  /etc/skel and target user files
  step_user_dirs        # 08  XDG user folders
  step_network          # 09  NetworkManager
  step_cleanup          # 09  temporary files

  msg "Done. Reboot and choose the 'Enlightenment' session in LightDM."
  echo "Full log: $LOG"
}

main
