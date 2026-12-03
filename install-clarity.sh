#!/usr/bin/env bash
# =============================================================================
#  Instalacion de Enlightenment (EFL + E + apps) sobre Debian 13 minimal
#  Uso (como root):   su -c "./instalar-clarity.sh [usuario]"
#                 o:  sudo ./instalar-clarity.sh [usuario]
#  El usuario es para quien se compila y se configuran las carpetas (xdg).
#  Si no se indica, se usa el primer usuario normal del sistema.
# =============================================================================
set -euo pipefail

# ----------------------------- Configuracion ---------------------------------
EFL_VER="1.29.0"
E_VER="0.28.0"
EFL_URL="https://download.enlightenment.org/rel/libs/efl/efl-${EFL_VER}.tar.xz"
E_URL="https://download.enlightenment.org/rel/apps/enlightenment/enlightenment-${E_VER}.tar.xz"
APPS_REPO="https://github.com/angellof18/enlightenment-apps.git"
BUILD_DIR="/var/tmp/clarity-build"
LOG="/var/log/instalar-clarity.log"

# --------------------------- Paquetes (Debian 13) ----------------------------
PKGS_BASE=(git wget ca-certificates xdg-user-dirs)

PKGS_EFL=(
  build-essential meson ninja-build pkg-config cmake
  libssl-dev libsystemd-dev systemd-dev libjpeg-dev libglib2.0-dev
  libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev liblua5.2-dev
  libfreetype-dev libfontconfig-dev libfribidi-dev libavahi-client-dev
  libharfbuzz-dev libibus-1.0-dev libx11-dev libxext-dev libxrender-dev
  libgl1-mesa-dev libopenjp2-7-dev libwebp-dev libgif-dev libtiff-dev
  libpoppler-dev libpoppler-cpp-dev libspectre-dev libraw-dev librsvg2-dev
  libudev-dev libmount-dev libdbus-1-dev libpulse-dev libsndfile1-dev
  libxcursor-dev libxcomposite-dev libxinerama-dev libxrandr-dev libxtst-dev
  libxss-dev libxdamage-dev doxygen libscim-dev libunwind-dev libheif-dev
  libluajit-5.1-dev libinput-dev check libpam0g-dev libexif-dev
  libpipewire-0.3-dev libxkbcommon-x11-dev
)

PKGS_E=(
  xwayland bluez rfkill network-manager bc pipewire pipewire-audio
  wireplumber acpid packagekit udisks2 libasound2-dev
)

PKGS_ESENCIALES=(lightdm lightdm-gtk-greeter-settings firefox-esr synaptic fastfetch)

# ------------------------------- Utilidades ----------------------------------
msg()  { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
aviso(){ printf '\033[1;33m[aviso]\033[0m %s\n' "$*" >&2; }
fallo(){ printf '\033[1;31m[error]\033[0m %s\n' "$*" >&2; exit 1; }

# 1. Debe ejecutarse como root
if [ "$(id -u)" -ne 0 ]; then
  fallo "Ejecuta como root:  su -c '$0'   o   sudo '$0'"
fi

# Registro de todo lo que sale por pantalla
mkdir -p "$(dirname "$LOG")"
exec > >(tee -a "$LOG") 2>&1
echo "Registro en $LOG  ($(date))"

export DEBIAN_FRONTEND=noninteractive

# 2. Comprobaciones del sistema
. /etc/os-release
[ "${ID:-}" = "debian" ] && [ "${VERSION_ID:-}" = "13" ] \
  || aviso "Probado solo en Debian 13; sistema detectado: ${PRETTY_NAME:-desconocido}"
[ "$(dpkg --print-architecture)" = "amd64" ] \
  || aviso "Probado solo en amd64 (arquitectura: $(dpkg --print-architecture))"
wget -q --spider https://download.enlightenment.org/ || fallo "Sin conexion a internet o al sitio de Enlightenment"

# 3. Usuario de destino
USUARIO="${1:-${SUDO_USER:-}}"
if [ -z "$USUARIO" ] || [ "$USUARIO" = "root" ]; then
  USUARIO="$(getent passwd | awk -F: '$3>=1000 && $3<60000 {print $1; exit}')"
fi
[ -n "$USUARIO" ] && id "$USUARIO" >/dev/null 2>&1 || fallo "No se encontro un usuario normal. Indica uno: $0 usuario"
HOME_U="$(getent passwd "$USUARIO" | cut -d: -f6)"
echo "Usuario de destino: $USUARIO ($HOME_U)"

como_usuario() { runuser -u "$USUARIO" -- env HOME="$HOME_U" "$@"; }

# Comprueba que todos los paquetes existan antes de instalar nada
verificar_paquetes() {
  local faltan=() p
  for p in "$@"; do
    apt-cache show "$p" >/dev/null 2>&1 || faltan+=("$p")
  done
  if [ "${#faltan[@]}" -gt 0 ]; then
    fallo "Paquetes no encontrados en los repositorios: ${faltan[*]}"
  fi
}
instalar() { verificar_paquetes "$@"; apt-get install -y "$@"; }

# ---------------------------------- Pasos -------------------------------------
msg "Actualizando indices e instalando herramientas base"
apt-get update
instalar "${PKGS_BASE[@]}"

msg "Instalando dependencias de EFL"
instalar "${PKGS_EFL[@]}"

mkdir -p "$BUILD_DIR"
chown "$USUARIO":"$(id -gn "$USUARIO")" "$BUILD_DIR"

# --- EFL ---
msg "Compilando EFL $EFL_VER"
if [ "$(pkg-config --modversion efl 2>/dev/null || true)" = "$EFL_VER" ]; then
  echo "EFL $EFL_VER ya esta instalado, se omite."
else
  como_usuario bash -c "cd '$BUILD_DIR' && rm -rf efl-$EFL_VER \
    && wget -q --show-progress -O efl.tar.xz '$EFL_URL' \
    && tar xf efl.tar.xz && cd efl-$EFL_VER \
    && meson setup --prefix=/usr --buildtype=release -Ddrm=true -Dwl=true build \
    && ninja -C build"
  ninja -C "$BUILD_DIR/efl-$EFL_VER/build" install
  ldconfig
fi

# --- Enlightenment ---
msg "Instalando dependencias de Enlightenment"
instalar "${PKGS_E[@]}"

msg "Compilando Enlightenment $E_VER"
como_usuario bash -c "cd '$BUILD_DIR' && rm -rf enlightenment-$E_VER \
  && wget -q --show-progress -O e.tar.xz '$E_URL' \
  && tar xf e.tar.xz && cd enlightenment-$E_VER \
  && meson setup --prefix=/usr --buildtype=release -Dwl=true build \
  && ninja -C build"
ninja -C "$BUILD_DIR/enlightenment-$E_VER/build" install
ldconfig

msg "Instalando archivos de sesion para LightDM"
SESDIR="$BUILD_DIR/enlightenment-$E_VER/build/data/session"
SES_X="$SESDIR/x/enlightenment.desktop"
[ -s "$SES_X" ] || fallo "El archivo de sesion generado esta vacio o no existe: $SES_X"
install -Dm644 "$SES_X" /usr/share/xsessions/enlightenment.desktop
# Sesion Wayland: archivo propio de Enlightenment (session/wl/)
SES_W="$SESDIR/wl/enlightenment-wayland.desktop"
if [ -s "$SES_W" ]; then
  install -Dm644 "$SES_W" /usr/share/wayland-sessions/enlightenment-wayland.desktop
else
  aviso "El archivo de sesion Wayland no existe o esta vacio: $SES_W (se omite)"
fi

# --- Aplicaciones EFL (.deb) ---
msg "Instalando aplicaciones EFL"
rm -rf "$BUILD_DIR/apps"
git clone --depth 1 "$APPS_REPO" "$BUILD_DIR/apps"
apt-get install -y "$BUILD_DIR"/apps/*.deb
apt-get -f install -y

# --- Aplicaciones esenciales ---
msg "Instalando aplicaciones esenciales"
instalar "${PKGS_ESENCIALES[@]}"

# --- Carpetas del usuario ---
msg "Creando carpetas de usuario"
como_usuario xdg-user-dirs-update || aviso "No se pudo ejecutar xdg-user-dirs-update"

# --- NetworkManager: dejar que gestione las interfaces ---
msg "Configurando NetworkManager"
IFACES=/etc/network/interfaces
if [ -f "$IFACES" ]; then
  cp -a "$IFACES" "$IFACES.bak-clarity"
  # Comenta todo lo que no sea la interfaz 'lo' (NetworkManager ignora las listadas ahi)
  awk '
    /^[[:space:]]*(auto|allow-[a-z-]+|iface)[[:space:]]+/ { split($0,a," "); st = (a[2]=="lo") ? 0 : 1 }
    /^[[:space:]]*source/ { st = 0 }
    { if (st && $0 !~ /^[[:space:]]*#/ && $0 !~ /^[[:space:]]*$/) print "#" $0; else print $0 }
  ' "$IFACES.bak-clarity" > "$IFACES"
  echo "Copia de seguridad: $IFACES.bak-clarity"
fi
systemctl enable NetworkManager >/dev/null 2>&1 || true

# --- Limpieza ---
msg "Limpiando archivos de compilacion"
rm -rf "$BUILD_DIR"

msg "Listo. Reinicia el equipo y elige la sesion 'Enlightenment' en LightDM."
echo "Registro completo: $LOG"
