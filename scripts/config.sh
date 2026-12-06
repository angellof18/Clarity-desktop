# shellcheck shell=bash
# =============================================================================
#  Clarity Desktop installer: configuration (versions, URLs, paths)
# =============================================================================

# Release assets. Bump the tag when you publish new files.
THEME_TAG="v4.0"
THEME_BASE="https://github.com/angellof18/Clarity-theme/releases/download/${THEME_TAG}"
DESKTOP_TAG="v1.0"
DESKTOP_BASE="https://github.com/angellof18/Clarity-desktop/releases/download/${DESKTOP_TAG}"

THEME_FILES=(
  Clarity-Dark.edj  Clarity-Dark-Float.edj
  Clarity-Black.edj Clarity-Black-Float.edj
  Clarity-Light.edj Clarity-Light-Float.edj
)

# efl-apps.tar.xz holds the .deb files: efl, enlightenment, ecrire, equate, evisum, ...
BUNDLE_FILES=(efl-apps.tar.xz icons.tar.xz themes.tar.xz)

# Paths
PREFIX="/usr"
BUILD_DIR="/var/tmp/clarity-build"
DL_DIR="$BUILD_DIR/downloads"
LOG="/var/log/clarity-desktop-install.log"

ELM_THEMES_DIR="$PREFIX/share/elementary/themes"
ELM_CONFIG_DIR="$PREFIX/share/elementary/config"
E_CONFIG_DIR="$PREFIX/share/enlightenment/data/config"
WALLPAPERS_DIR="$PREFIX/share/backgrounds/clarity"
DOC_DIR="$PREFIX/share/doc/clarity-desktop"
