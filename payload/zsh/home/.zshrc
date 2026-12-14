# Interactive zsh entrypoint.
#
# Keep this file small. The real configuration lives in
# ~/.config/zsh/conf.d and is sourced in filename order.
#
# Bash remains the login shell on Omarchy. This file is reached through the
# terminal or through the bash-bridge module; chsh is deliberately not used.

[[ $- == *i* ]] || return

typeset -g DOTFILES_ZSH_DIR="${DOTFILES_ZSH_DIR:-$HOME/.config/zsh}"

# Omarchy's session environment: OMARCHY_PATH, mise wrappers, PATH.
if [[ -r /usr/share/omarchy/default/bash/env-bootstrap ]]; then
  source /usr/share/omarchy/default/bash/env-bootstrap
fi

# Older Omarchy layouts used ~/.local/share/omarchy.
if [[ -z ${OMARCHY_PATH:-} && -r $HOME/.local/share/omarchy/default/bash/env-bootstrap ]]; then
  source "$HOME/.local/share/omarchy/default/bash/env-bootstrap"
fi

if [[ -d $DOTFILES_ZSH_DIR/conf.d ]]; then
  for conf in "$DOTFILES_ZSH_DIR"/conf.d/*.zsh(N); do
    source "$conf"
  done
fi
