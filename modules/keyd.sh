MODULE_NAME=keyd
MODULE_ORDER=80
MODULE_DESC="System keyd mapping (default profile, or alt via KEYD_PROFILE=alt)"
MODULE_DEFAULT=0
MODULE_REQUIRES=(keyd)
MODULE_PACKAGES_ARCH=(keyd)
MODULE_PACKAGES_DEBIAN=(keyd)
MODULE_PACKAGES_FEDORA=(keyd)
MODULE_OMARCHY=safe
MODULE_PROOT=skip
MODULE_TERMUX=skip
MODULE_BRAZO_NATIVE=skip

module_apply() {
  local profile=${KEYD_PROFILE:-default}
  local source="$ROOT_DIR/payload/keyd/profiles/$profile.conf"

  if [[ ! -r $source ]]; then
    error "unknown keyd profile: $profile (expected default or alt)"
    return 1
  fi

  info "Applying keyd profile: $profile"
  system_copy "$source" /etc/keyd/default.conf keyd 0644 || return 1

  if have systemctl; then
    run sudo systemctl enable --now keyd || warn "could not enable keyd"
  fi

  if have keyd; then
    run sudo keyd reload || warn "keyd reload failed"
  fi
}

module_remove() {
  local ts module strategy source target backup extra

  # Restore the backup recorded by the keyd module, then remove only our
  # manifest entries.
  while IFS=$'\t' read -r ts module strategy source target backup extra; do
    [[ -n ${target:-} ]] || continue
    if [[ $strategy == system ]]; then
      if (( ALLOW_SYSTEM )); then
        restore_backup "$backup" "$target"
      else
        warn "not restoring $target without --allow-system"
      fi
    fi
  done < <(manifest_entries_for keyd)

  manifest_remove_entries_for keyd

  if have keyd; then
    run sudo keyd reload || true
  fi
}
