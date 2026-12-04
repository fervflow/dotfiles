# Late local overrides. This is intentionally untracked.
#
# Put machine-specific aliases, functions and PATH additions here. It loads
# after every shared fragment, so it has the final word.

if [[ -r $DOTFILES_ZSH_DIR/local.zsh ]]; then
  source "$DOTFILES_ZSH_DIR/local.zsh"
fi
