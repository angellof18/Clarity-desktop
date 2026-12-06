# shellcheck shell=bash
# 08 - Default files for users (/etc/skel and the target user) and XDG folders

step_user_files() {
  if [ ! -d "$REPO_DIR/etc-skel" ]; then
    warn "No etc-skel/ folder in the repository; no default user files were installed"
    return 0
  fi

  msg "Installing default user files"
  cp -a --no-preserve=ownership "$REPO_DIR/etc-skel/." /etc/skel/
  chown -R root:root /etc/skel

  # Existing user: copy only the files they do not have yet
  local src rel dest
  while IFS= read -r -d '' src; do
    rel="${src#"$REPO_DIR"/etc-skel/}"
    dest="$TARGET_HOME/$rel"
    if [ ! -e "$dest" ]; then
      as_user mkdir -p "$(dirname "$dest")"
      install -m644 -o "$TARGET_USER" -g "$TARGET_GROUP" "$src" "$dest"
      echo "  copied: ~/$rel"
    fi
  done < <(find "$REPO_DIR/etc-skel" -type f -print0)
}

step_user_dirs() {
  msg "Creating user folders"
  if ! command -v xdg-user-dirs-update >/dev/null 2>&1; then
    warn "xdg-user-dirs is not installed; add it to lists/base.txt or lists/essential-apps.txt"
    return 0
  fi
  # Use the system locale so folders get localized names (Descargas, Documentos, ...)
  [ -r /etc/default/locale ] && . /etc/default/locale || true
  as_user env LANG="${LANG:-C.UTF-8}" xdg-user-dirs-update --force \
    || warn "xdg-user-dirs-update failed"
}
