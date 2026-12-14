MODULE_NAME=terminal-alacritty
MODULE_ORDER=60
MODULE_DESC="Alacritty personal settings; imports a platform theme fragment"
MODULE_DEFAULT=0
MODULE_REQUIRES=(alacritty)
MODULE_PACKAGES_ARCH=(alacritty)
MODULE_PACKAGES_DEBIAN=(alacritty)
MODULE_PACKAGES_FEDORA=(alacritty)
MODULE_OMARCHY=safe

module_apply() {
  local dir="$HOME/.config/alacritty"
  local main="$dir/alacritty.toml"
  local tmp
  local -a imports=(
    '"~/.config/alacritty/fer.toml"'
    '"~/.config/alacritty/keyboard.toml"'
  )

  # The platform owns palette fragments: Omarchy publishes one at its state
  # path, while other platforms (for example brazo) write
  # ~/.config/alacritty/theme.toml. Personal imports always come after it.
  if (( IS_OMARCHY )); then
    imports=('"~/.local/state/omarchy/current/theme/alacritty.toml"' "${imports[@]}")
  elif [[ -r $dir/theme.toml ]]; then
    imports=('"~/.config/alacritty/theme.toml"' "${imports[@]}")
  fi

  tmp=$(mktemp)
  {
    printf '[general]\n'
    printf 'live_config_reload = true\n'
    printf 'import = [\n'
    printf '  %s,\n' "${imports[@]}"
    printf ']\n'
  } > "$tmp"

  # Preflight before mutating any target, so a refused main config does not
  # leave the two fragment links half-applied.
  if [[ -e $main ]] && ! cmp -s -- "$tmp" "$main" && (( ! FORCE )); then
    warn "conflict: $main exists (use --force to back up and replace)"
    rm -f -- "$tmp"
    return 1
  fi

  link_file \
    "$ROOT_DIR/payload/terminal-alacritty/home/.config/alacritty/fer.toml" \
    "$dir/fer.toml" terminal-alacritty || { rm -f -- "$tmp"; return 1; }
  link_file \
    "$ROOT_DIR/payload/terminal-alacritty/home/.config/alacritty/keyboard.toml" \
    "$dir/keyboard.toml" terminal-alacritty || { rm -f -- "$tmp"; return 1; }

  if ! copy_file "$tmp" "$main" terminal-alacritty 0644; then
    rm -f -- "$tmp"
    return 1
  fi
  rm -f -- "$tmp"
}
