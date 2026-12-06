# shellcheck shell=bash
# 01 - System checks and target user

step_preflight() {
  msg "Checking the system"

  . /etc/os-release
  if [ "${ID:-}" != "debian" ] || [ "${VERSION_ID:-}" != "13" ]; then
    warn "Only tested on Debian 13. Detected: ${PRETTY_NAME:-unknown}"
  fi
  if [ "$(dpkg --print-architecture)" != "amd64" ]; then
    warn "Only tested on amd64 (found: $(dpkg --print-architecture))"
  fi

  local d
  for d in lists profiles; do
    [ -d "$REPO_DIR/$d" ] || die "Missing '$d/' in the repository. Run the script from the cloned repository."
  done

  wget --version >/dev/null 2>&1 || { apt-get update && apt-get install -y wget ca-certificates; }
  wget -q --spider https://github.com/ || die "Cannot reach github.com"

  resolve_target_user
}

# Sets TARGET_USER, TARGET_GROUP and TARGET_HOME
resolve_target_user() {
  if [ -z "$TARGET_USER" ]; then
    TARGET_USER="${SUDO_USER:-}"
  fi
  if [ -z "$TARGET_USER" ] || [ "$TARGET_USER" = "root" ]; then
    TARGET_USER="$(getent passwd | awk -F: '$3>=1000 && $3<60000 {print $1; exit}')"
  fi
  if [ -z "$TARGET_USER" ] || ! id "$TARGET_USER" >/dev/null 2>&1; then
    die "No normal user found. Pass one with: $0 --user NAME"
  fi
  TARGET_GROUP="$(id -gn "$TARGET_USER")"
  TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
  echo "Target user: $TARGET_USER ($TARGET_HOME)"
}
