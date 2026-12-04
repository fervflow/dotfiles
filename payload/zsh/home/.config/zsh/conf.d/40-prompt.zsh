# Prompt selection.
#
# Default: Oh My Posh with the personal theme.
# Opt-in: Starship with the OMP-like theme in this directory.
# Set DOTFILES_PROMPT in ~/.config/zsh/local.env (or the environment).

typeset -g DOTFILES_PROMPT="${DOTFILES_PROMPT:-ohmyposh}"

_dotfiles_minimal_prompt() {
  PROMPT='%F{blue}%~%f %# '
}

case $DOTFILES_PROMPT in
  ohmyposh)
    if (( $+commands[oh-my-posh] )) && [[ -r $HOME/.config/ohmyposh/ferv-theme.toml ]]; then
      eval "$(oh-my-posh init zsh --config "$HOME/.config/ohmyposh/ferv-theme.toml")"
    else
      print -u2 "dotfiles: oh-my-posh or its theme is missing; using fallback prompt"
      _dotfiles_minimal_prompt
    fi
    ;;
  starship)
    if (( $+commands[starship] )); then
      if [[ -r $DOTFILES_ZSH_DIR/starship.toml ]]; then
        export STARSHIP_CONFIG="$DOTFILES_ZSH_DIR/starship.toml"
      fi
      eval "$(starship init zsh)"
    else
      print -u2 "dotfiles: starship is missing; using fallback prompt"
      _dotfiles_minimal_prompt
    fi
    ;;
  none)
    _dotfiles_minimal_prompt
    ;;
  *)
    print -u2 "dotfiles: unknown DOTFILES_PROMPT=$DOTFILES_PROMPT; using fallback prompt"
    _dotfiles_minimal_prompt
    ;;
esac
