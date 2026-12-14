MODULE_NAME=git
MODULE_ORDER=70
MODULE_DESC="Personal Git settings via an XDG include"
MODULE_DEFAULT=1
MODULE_REQUIRES=(git)
MODULE_PACKAGES_ARCH=(git)
MODULE_PACKAGES_DEBIAN=(git)
MODULE_PACKAGES_FEDORA=(git)
MODULE_OMARCHY=safe

module_apply() {
  local main_config="$HOME/.config/git/config"
  local include_line

  link_file \
    "$ROOT_DIR/payload/git/home/.config/git/fer.gitconfig" \
    "$HOME/.config/git/fer.gitconfig" git || return 1

  if ! grep -Fq 'path = ~/.config/git/fer.gitconfig' "$main_config" 2>/dev/null; then
    include_line=$'[include]\n\tpath = ~/.config/git/fer.gitconfig'
    append_block "$main_config" git include "$include_line" || return 1
  else
    ok "$main_config already includes fer.gitconfig"
  fi
}
