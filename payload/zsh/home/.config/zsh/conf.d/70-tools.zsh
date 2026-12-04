# Tool integrations.
#
# fzf: load key bindings only. Do NOT source fzf's completion script here:
# it rebinds Tab and would fight fzf-tab. fzf-tab owns Tab.

if (( $+commands[mise] )); then
  eval "$(mise activate zsh)"
fi

if (( $+commands[zoxide] )); then
  eval "$(zoxide init zsh)"
fi

if (( $+commands[fzf] )); then
  for f in \
    /usr/share/fzf/key-bindings.zsh \
    /usr/share/doc/fzf/examples/key-bindings.zsh \
    "$HOME/.fzf/shell/key-bindings.zsh"; do
    if [[ -r $f ]]; then
      source "$f"
      break
    fi
  done
fi

if (( $+commands[direnv] )); then
  eval "$(direnv hook zsh)"
fi
