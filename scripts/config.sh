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

# .deb bundles, split so that changing one app does not mean re-uploading everything.
# They are installed together in this order (see 04-efl-debs.sh):
#   efl-core.tar.xz       the EFL libraries (efl*.deb)
#   enlightenment.tar.xz  the Enlightenment window manager (enlightenment*.deb)
#   efl-apps.tar.xz       apps: ecrire, terminology, evisum, equate, rage, entice, ...
DEB_BUNDLES=(efl-core.tar.xz enlightenment.tar.xz efl-apps.tar.xz)

# Everything downloaded from the Clarity-desktop release (the .deb bundles plus the data bundles)
BUNDLE_FILES=("${DEB_BUNDLES[@]}" icons.tar.xz themes.tar.xz)

# Paths
PREFIX="/usr"
BUILD_DIR="/var/tmp/clarity-build"
DL_DIR="$BUILD_DIR/downloads"
LOG="/var/log/clarity-desktop-install.log"

ELM_THEMES_DIR="$PREFIX/share/elementary/themes"
ELM_CONFIG_DIR="$PREFIX/share/elementary/config"
E_CONFIG_DIR="$PREFIX/share/enlightenment/data/config"
WALLPAPERS_DIR="$PREFIX/share/enlightenment/data/backgrounds"
DOC_DIR="$PREFIX/share/doc/clarity-desktop"
