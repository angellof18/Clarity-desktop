#!/usr/bin/env bash
# =============================================================================
#  Clarity Desktop installer
#
#  Turns a minimal Debian 13 (amd64) into an Enlightenment desktop with the
#  Clarity theme: EFL and Enlightenment (compiled from source), EFL apps,
#  Clarity themes, desktop profiles, wallpapers, GTK theme and icons.
#
#  Usage (run from the cloned repository, as root):
#      su -c "./install-clarity.sh [options]"
#      sudo ./install-clarity.sh [options]
#
#  Options:
#      -u, --user NAME       User to build for and set up (default: first normal user)
#          --skip-checksums  Do not verify SHA256SUMS of the release assets (not recommended)
#      -h, --help            Show this help
# =============================================================================
set -euo pipefail

# su without "-" keeps a PATH that lacks /usr/sbin (runuser, ldconfig, ...)
export PATH="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:$PATH"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ------------------------------ Configuration --------------------------------
EFL_VER="1.29.0"
E_VER="0.28.0"
EFL_URL="https://download.enlightenment.org/rel/libs/efl/efl-${EFL_VER}.tar.xz"
E_URL="https://download.enlightenment.org/rel/apps/enlightenment/enlightenment-${E_VER}.tar.xz"

THEME_TAG="v4.0"
THEME_BASE="https://github.com/angellof18/Clarity-theme/releases/download/${THEME_TAG}"
DESKTOP_TAG="v1.0"
DESKTOP_BASE="https://github.com/angellof18/Clarity-desktop/releases/download/${DESKTOP_TAG}"

THEME_FILES=(
  Clarity-Dark.edj  Clarity-Dark-Float.edj
  Clarity-Black.edj Clarity-Black-Float.edj
  Clarity-Light.edj Clarity-Light-Float.edj
)
BUNDLE_FILES=(efl-apps.tar.xz icons.tar.xz themes.tar.xz)

PREFIX="/usr"
BUILD_DIR="/var/tmp/clarity-build"
DL_DIR="$BUILD_DIR/downloads"
STATE_DIR="/var/lib/clarity-desktop"
LOG="/var/log/clarity-desktop-install.log"

ELM_THEMES_DIR="$PREFIX/share/elementary/themes"
E_CONFIG_DIR="$PREFIX/share/enlightenment/data/config"
WALLPAPERS_DIR="$PREFIX/share/backgrounds/clarity"
DOC_DIR="$PREFIX/share/doc/clarity-desktop"

# --------------------------------- Helpers -----------------------------------
msg()  { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m[warning]\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[error]\033[0m %s\n' "$*" >&2; exit 1; }

usage() { sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; }

TARGET_USER=""
SKIP_CHECKSUMS=0
while [ $# -gt 0 ]; do
  case "$1" in
    -u|--user)         [ $# -ge 2 ] || die "Option $1 needs a value"; TARGET_USER="$2"; shift 2 ;;
    --skip-checksums)  SKIP_CHECKSUMS=1; shift ;;
    -h|--help)         usage; exit 0 ;;
    *)                 die "Unknown option: $1 (use --help)" ;;
  esac
done

# 1. Must run as root
if [ "$(id -u)" -ne 0 ]; then
  die "Run as root:  su -c '$0'   or   sudo '$0'"
fi

# Log everything
mkdir -p "$(dirname "$LOG")"
exec > >(tee -a "$LOG") 2>&1
echo "Log: $LOG  ($(date))"
trap 'echo "[error] Failed at line $LINENO (command: $BASH_COMMAND). See $LOG" >&2' ERR

export DEBIAN_FRONTEND=noninteractive

# 2. System checks
. /etc/os-release
if [ "${ID:-}" != "debian" ] || [ "${VERSION_ID:-}" != "13" ]; then
  warn "Only tested on Debian 13. Detected: ${PRETTY_NAME:-unknown}"
fi
if [ "$(dpkg --print-architecture)" != "amd64" ]; then
  warn "Only tested on amd64 (found: $(dpkg --print-architecture))"
fi
for d in lists profiles; do
  [ -d "$SCRIPT_DIR/$d" ] || die "Missing '$d/' next to the script. Run it from the cloned repository."
done
wget --version >/dev/null 2>&1 || { apt-get update && apt-get install -y wget ca-certificates; }
wget -q --spider https://download.enlightenment.org/ || die "Cannot reach download.enlightenment.org"
wget -q --spider https://github.com/ || die "Cannot reach github.com"

# 3. Target user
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

as_user() { runuser -u "$TARGET_USER" -- env HOME="$TARGET_HOME" "$@"; }

read_list() { grep -v -E '^[[:space:]]*(#|$)' "$1"; }

check_packages() {
  local missing=() p
  for p in "$@"; do
    apt-cache show "$p" >/dev/null 2>&1 || missing+=("$p")
  done
  [ "${#missing[@]}" -eq 0 ] || die "Packages not found in the repositories: ${missing[*]}"
}
apt_install() { check_packages "$@"; apt-get install -y "$@"; }

need_build() { [ "$(cat "$STATE_DIR/$1" 2>/dev/null || true)" != "$2" ]; }
mark_built() { install -d "$STATE_DIR"; echo "$2" > "$STATE_DIR/$1"; }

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
  [ -f "$SCRIPT_DIR/SHA256SUMS" ] || die "SHA256SUMS not found in the repository (or use --skip-checksums)"
  expected="$(awk -v n="$name" '$2==n || $2=="*" n {print $1; exit}' "$SCRIPT_DIR/SHA256SUMS")"
  [ -n "$expected" ] || die "No checksum for $name in SHA256SUMS"
  actual="$(sha256sum "$file" | awk '{print $1}')"
  [ "$expected" = "$actual" ] || die "Checksum mismatch for $name (expected $expected, got $actual)"
}

# Verify an Enlightenment tarball with the .sha256 file published next to it
verify_upstream() { # TARBALL URL
  local tarball="$1" url="$2" sumfile expected actual
  sumfile="$tarball.sha256"
  if ! wget -q --tries=3 -O "$sumfile" "$url.sha256"; then
    warn "No .sha256 published for $(basename "$tarball"); skipping upstream checksum"
    rm -f "$sumfile"
    return 0
  fi
  expected="$(grep -o -E '[0-9a-fA-F]{64}' "$sumfile" | head -n1 | tr 'A-F' 'a-f')"
  [ -n "$expected" ] || die "Could not read the checksum from $(basename "$sumfile")"
  actual="$(sha256sum "$tarball" | awk '{print $1}')"
  [ "$expected" = "$actual" ] || die "Checksum mismatch for $(basename "$tarball")"
  echo "OK: $(basename "$tarball")"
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

# ---------------------------------- Steps ------------------------------------
msg "Installing base tools"
apt-get update
apt_install $(read_list "$SCRIPT_DIR/lists/base.txt")

install -d "$BUILD_DIR" "$DL_DIR"
chmod 755 "$BUILD_DIR" "$DL_DIR"
chown "$TARGET_USER:$TARGET_GROUP" "$BUILD_DIR"

msg "Downloading and verifying release assets"
for f in "${THEME_FILES[@]}"; do
  download "$THEME_BASE/$f" "$DL_DIR/$f"
  verify_asset "$DL_DIR/$f"
done
for f in "${BUNDLE_FILES[@]}"; do
  download "$DESKTOP_BASE/$f" "$DL_DIR/$f"
  verify_asset "$DL_DIR/$f"
done

# --- EFL ---
msg "EFL $EFL_VER"
if need_build efl "$EFL_VER"; then
  apt_install $(read_list "$SCRIPT_DIR/lists/efl-build-deps.txt")
  download "$EFL_URL" "$BUILD_DIR/efl.tar.xz"
  verify_upstream "$BUILD_DIR/efl.tar.xz" "$EFL_URL"
  as_user bash -c "cd '$BUILD_DIR' && rm -rf efl-$EFL_VER \
    && tar xf efl.tar.xz && cd efl-$EFL_VER \
    && meson setup --prefix=$PREFIX --buildtype=release -Ddrm=true -Dwl=true build \
    && ninja -C build"
  ninja -C "$BUILD_DIR/efl-$EFL_VER/build" install
  ldconfig
  mark_built efl "$EFL_VER"
else
  echo "EFL $EFL_VER is already installed, skipping."
fi

# --- Enlightenment ---
msg "Enlightenment $E_VER"
apt_install $(read_list "$SCRIPT_DIR/lists/enlightenment-deps.txt")
E_SRC="$BUILD_DIR/enlightenment-$E_VER"
if need_build enlightenment "$E_VER"; then
  download "$E_URL" "$BUILD_DIR/e.tar.xz"
  verify_upstream "$BUILD_DIR/e.tar.xz" "$E_URL"
  as_user bash -c "cd '$BUILD_DIR' && rm -rf enlightenment-$E_VER \
    && tar xf e.tar.xz && cd enlightenment-$E_VER \
    && meson setup --prefix=$PREFIX --buildtype=release -Dwl=true build \
    && ninja -C build"
  ninja -C "$E_SRC/build" install
  ldconfig

  msg "Installing session files for LightDM"
  SES_X="$E_SRC/build/data/session/x/enlightenment.desktop"
  SES_W="$E_SRC/build/data/session/wl/enlightenment-wayland.desktop"
  [ -s "$SES_X" ] || die "The generated X11 session file is missing or empty: $SES_X"
  install -Dm644 "$SES_X" "$PREFIX/share/xsessions/enlightenment.desktop"
  if [ -s "$SES_W" ]; then
    install -Dm644 "$SES_W" "$PREFIX/share/wayland-sessions/enlightenment-wayland.desktop"
  else
    warn "Wayland session file missing or empty, skipping: $SES_W"
  fi
  mark_built enlightenment "$E_VER"
else
  echo "Enlightenment $E_VER is already installed, skipping."
fi

# --- Clarity themes (Enlightenment / Elementary) ---
msg "Installing Clarity themes"
for f in "${THEME_FILES[@]}"; do
  install -Dm644 "$DL_DIR/$f" "$ELM_THEMES_DIR/$f"
done

# --- Desktop profiles ---
msg "Installing desktop profiles"
for d in "$SCRIPT_DIR"/profiles/*/; do
  [ -d "$d" ] || continue
  name="$(basename "$d")"
  install -d -m755 "$E_CONFIG_DIR/$name"
  find "$d" -maxdepth 1 -type f -name '*.cfg' -exec install -m644 -t "$E_CONFIG_DIR/$name" {} +
  echo "Profile installed: $name"
done
if [ -f "$SCRIPT_DIR/profiles/profile.cfg" ]; then
  install -m644 "$SCRIPT_DIR/profiles/profile.cfg" "$E_CONFIG_DIR/profile.cfg"
  echo "Default profile set (profile.cfg)"
fi

# --- Elementary config per profile (holds the Clarity theme selection) ---
# Repo layout: elementary-config/<ProfileName>/base.cfg  ->  $PREFIX/share/elementary/config/<ProfileName>/
if [ -d "$SCRIPT_DIR/elementary-config" ]; then
  msg "Installing Elementary profile configs"
  for d in "$SCRIPT_DIR"/elementary-config/*/; do
    [ -d "$d" ] || continue
    name="$(basename "$d")"
    install -d -m755 "$PREFIX/share/elementary/config/$name"
    find "$d" -maxdepth 1 -type f -name '*.cfg' -exec install -m644 -t "$PREFIX/share/elementary/config/$name" {} +
    echo "Elementary config installed: $name"
  done
fi

# --- Wallpapers ---
if [ -d "$SCRIPT_DIR/wallpapers" ]; then
  msg "Installing wallpapers"
  install -d "$WALLPAPERS_DIR"
  cp -a --no-preserve=ownership "$SCRIPT_DIR/wallpapers/." "$WALLPAPERS_DIR/"
  chmod -R u=rwX,go=rX "$WALLPAPERS_DIR"
fi

# --- GTK themes and icons ---
msg "Installing GTK themes and icons"
install_bundle themes "$PREFIX/share/themes"
install_bundle icons  "$PREFIX/share/icons"

# --- EFL apps (.deb) ---
msg "Installing EFL apps"
# Keep apt from replacing the EFL compiled above with Debian's older packages
cat > /etc/apt/preferences.d/clarity-no-debian-efl <<'EOF'
Package: libefl* libelementary* libeina* libeet* libevas* libecore* libedje* libeolian* libeldbus* libefreet* libeeze* libemotion* libethumb* libeio* efl* elementary* enlightenment*
Pin: release *
Pin-Priority: -1
EOF
APPS_TMP="$(mktemp -d "$BUILD_DIR/apps.XXXXXX")"
tar -xf "$DL_DIR/efl-apps.tar.xz" -C "$APPS_TMP" --no-same-owner
chmod -R u=rwX,go=rX "$APPS_TMP"
mapfile -t DEBS < <(find "$APPS_TMP" -name '*.deb' | sort)
[ "${#DEBS[@]}" -gt 0 ] || die "No .deb files found in efl-apps.tar.xz"
apt-get install -y "${DEBS[@]}"
rm -rf "$APPS_TMP"

# --- Essential applications ---
msg "Installing essential applications"
apt_install $(read_list "$SCRIPT_DIR/lists/essential-apps.txt")

# --- Default files for users (/etc/skel and the target user) ---
if [ -d "$SCRIPT_DIR/etc-skel" ]; then
  msg "Installing default user files"
  cp -a --no-preserve=ownership "$SCRIPT_DIR/etc-skel/." /etc/skel/
  chown -R root:root /etc/skel

  # Existing user: copy only the files they do not have yet
  while IFS= read -r -d '' src; do
    rel="${src#"$SCRIPT_DIR"/etc-skel/}"
    dest="$TARGET_HOME/$rel"
    if [ ! -e "$dest" ]; then
      as_user mkdir -p "$(dirname "$dest")"
      install -m644 -o "$TARGET_USER" -g "$TARGET_GROUP" "$src" "$dest"
      echo "  copied: ~/$rel"
    fi
  done < <(find "$SCRIPT_DIR/etc-skel" -type f -print0)
else
  warn "No etc-skel/ folder next to the script; no default user files were installed"
fi

msg "Creating user folders"
if command -v xdg-user-dirs-update >/dev/null 2>&1; then
  # Use the system locale so folders get localized names (Descargas, Documentos, ...)
  [ -r /etc/default/locale ] && . /etc/default/locale || true
  as_user env LANG="${LANG:-C.UTF-8}" xdg-user-dirs-update --force \
    || warn "xdg-user-dirs-update failed"
else
  warn "xdg-user-dirs is not installed; add it to lists/base.txt or lists/essential-apps.txt"
fi

# --- NetworkManager: let it manage the interfaces ---
msg "Configuring NetworkManager"
IFACES=/etc/network/interfaces
if [ -f "$IFACES" ] && [ ! -f "$IFACES.bak-clarity" ]; then
  cp -a "$IFACES" "$IFACES.bak-clarity"
  # Comment out everything except the loopback ('lo'); NetworkManager ignores listed interfaces
  awk '
    /^[[:space:]]*(auto|allow-[a-z-]+|iface)[[:space:]]+/ { split($0,a," "); st = (a[2]=="lo") ? 0 : 1 }
    /^[[:space:]]*source/ { st = 0 }
    { if (st && $0 !~ /^[[:space:]]*#/ && $0 !~ /^[[:space:]]*$/) print "#" $0; else print $0 }
  ' "$IFACES.bak-clarity" > "$IFACES"
  echo "Backup saved: $IFACES.bak-clarity"
fi
systemctl enable NetworkManager >/dev/null 2>&1 || true

# --- Cleanup ---
msg "Cleaning up"
rm -rf "$BUILD_DIR"

msg "Done. Reboot and choose the 'Enlightenment' session in LightDM."
echo "Full log: $LOG"
