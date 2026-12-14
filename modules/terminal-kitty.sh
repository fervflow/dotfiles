MODULE_NAME=terminal-kitty
MODULE_ORDER=50
MODULE_DESC="Kitty settings layered on top of Omarchy's theme include"
MODULE_DEFAULT=1
MODULE_REQUIRES=(kitty)
MODULE_PACKAGES_ARCH=(kitty)
MODULE_PACKAGES_DEBIAN=(kitty)
MODULE_PACKAGES_FEDORA=(kitty)
MODULE_OMARCHY=safe

module_apply() {
  local conf="$HOME/.config/kitty/kitty.conf"
  local personal="$HOME/.config/kitty/fer.conf"

  link_file \
    "$ROOT_DIR/payload/terminal-kitty/home/.config/kitty/fer.conf" \
    "$personal" terminal-kitty || return 1

  # Omarchy's shipped kitty.conf already includes the theme. Only add it when
  # it is missing; do not remove a pre-existing include on `remove`.
  if (( IS_OMARCHY )); then
    ensure_line "$conf" \
      'include ~/.local/state/omarchy/current/theme/kitty.conf' \
      terminal-kitty || return 1
  fi

  # Load the personal fragment after the theme include. The block is idempotent.
  append_block "$conf" terminal-kitty fer \
    'include ~/.config/kitty/fer.conf' || return 1
}
