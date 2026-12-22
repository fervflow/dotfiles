MODULE_NAME=zsh
MODULE_ORDER=10
MODULE_DESC="Zsh interactive shell (Antidote, F-Sy-H, fzf-tab, layered config)"
MODULE_DEFAULT=1
MODULE_REQUIRES=(zsh git fzf eza zoxide)
MODULE_PACKAGES_ARCH=(zsh fzf git eza zoxide)
MODULE_PACKAGES_DEBIAN=(zsh fzf git eza zoxide)
MODULE_PACKAGES_FEDORA=(zsh fzf git eza zoxide)
MODULE_OMARCHY=safe

module_install_deps() {
  local antidote_dir="${XDG_DATA_HOME:-$HOME/.local/share}/antidote"

  if [[ -r $antidote_dir/antidote.zsh ]]; then
    return 0
  fi

  info "Antidote is not installed at $antidote_dir"
  if (( DRY_RUN )); then
    printf '  would clone https://github.com/mattmc3/antidote into %s\n' "$antidote_dir"
    return 0
  fi

  if ! { (( INSTALL_DEPS )) || confirm "Install Antidote now?" yes; }; then
    die "Antidote is required by the zsh module"
  fi

  run mkdir -p -- "$(dirname -- "$antidote_dir")"
  run git clone --depth=1 https://github.com/mattmc3/antidote "$antidote_dir"
}

module_apply() {
  link_file "$ROOT_DIR/payload/zsh/home/.zshrc" "$HOME/.zshrc" zsh || return 1
  link_file "$ROOT_DIR/payload/zsh/home/.zprofile" "$HOME/.zprofile" zsh || return 1
  link_tree "$ROOT_DIR/payload/zsh/home/.config/zsh" "$HOME/.config/zsh" zsh || return 1
  link_file \
    "$ROOT_DIR/payload/zsh/home/.config/ohmyposh/ferv-theme.toml" \
    "$HOME/.config/ohmyposh/ferv-theme.toml" zsh || return 1
}
