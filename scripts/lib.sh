# shellcheck shell=bash
# =============================================================================
#  Clarity Desktop installer: shared helpers
#  Uses REPO_DIR, TARGET_*, SKIP_CHECKSUMS and the paths from config.sh.
# =============================================================================

msg()  { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m[warning]\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[error]\033[0m %s\n' "$*" >&2; exit 1; }

require_root() {
  if [ "$(id -u)" -ne 0 ]; then
    die "Run as root:  su -c '$0'   or   sudo '$0'"
  fi
}

# Send everything to the terminal and to the log file
setup_logging() {
  mkdir -p "$(dirname "$LOG")"
  exec > >(tee -a "$LOG") 2>&1
  echo "Log: $LOG  ($(date))"
  trap 'echo "[error] Failed at line $LINENO (command: $BASH_COMMAND). See $LOG" >&2' ERR
}

# Run a command as the target user
as_user() { runuser -u "$TARGET_USER" -- env HOME="$TARGET_HOME" "$@"; }

# Print the non-empty, non-comment lines of a list file
read_list() { grep -v -E '^[[:space:]]*(#|$)' "$1"; }

check_packages() {
  local missing=() p
  for p in "$@"; do
    apt-cache show "$p" >/dev/null 2>&1 || missing+=("$p")
  done
  [ "${#missing[@]}" -eq 0 ] || die "Packages not found in the repositories: ${missing[*]}"
}
apt_install() { check_packages "$@"; apt-get install -y "$@"; }

download() { # URL DEST
  wget -q --show-progress --tries=3 -O "$2" "$1" || die "Download failed: $1"
}

# Verify a release asset against SHA256SUMS (kept in this repository)
verify_asset() { # FILE
  local file="$1" name expected actual
  name="$(basename "$file")"
  if [ "$SKIP_CHECKSUMS" -eq 1 ]; then
    warn "Skipping checksum verification for $name"
    return 0
  fi
  [ -f "$REPO_DIR/SHA256SUMS" ] || die "SHA256SUMS not found in the repository (or use --skip-checksums)"
  expected="$(awk -v n="$name" '$2==n || $2=="*" n {print $1; exit}' "$REPO_DIR/SHA256SUMS")"
  [ -n "$expected" ] || die "No checksum for $name in SHA256SUMS"
  actual="$(sha256sum "$file" | awk '{print $1}')"
  [ "$expected" = "$actual" ] || die "Checksum mismatch for $name (expected $expected, got $actual)"
}

# Extract a themes/icons bundle into DEST; loose files (CREDITS.md, ...) go to the doc folder
install_bundle() { # NAME (themes|icons) DEST
  local name="$1" dest="$2" tmp src item
  tmp="$(mktemp -d "$BUILD_DIR/bundle.XXXXXX")"
  tar -xf "$DL_DIR/$name.tar.xz" -C "$tmp" --no-same-owner
  chmod -R u=rwX,go=rX "$tmp"
  src="$tmp"
  if [ "$(find "$tmp" -mindepth 1 -maxdepth 1 | wc -l)" -eq 1 ] && [ -d "$tmp/$name" ]; then
    src="$tmp/$name"
  fi
  install -d "$dest" "$DOC_DIR/$name"
  for item in "$src"/*; do
    [ -e "$item" ] || continue
    if [ -d "$item" ]; then
      rm -rf "${dest:?}/$(basename "$item")"
      cp -a --no-preserve=ownership "$item" "$dest/"
      if [ "$name" = "icons" ] && command -v gtk-update-icon-cache >/dev/null 2>&1; then
        gtk-update-icon-cache -q -f "$dest/$(basename "$item")" || true
      fi
    else
      install -m644 "$item" "$DOC_DIR/$name/"
    fi
  done
  rm -rf "$tmp"
}
