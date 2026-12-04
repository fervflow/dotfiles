# Plugin manager and completion initialization.

typeset -g ANTIDOTE_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/antidote"
typeset -g ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=8'
typeset -g ZSH_AUTOSUGGEST_USE_ASYNC=1

if [[ -r $ANTIDOTE_DIR/antidote.zsh ]]; then
  source "$ANTIDOTE_DIR/antidote.zsh"
  if ! antidote load "$DOTFILES_ZSH_DIR/plugins.txt"; then
    print -u2 "dotfiles: antidote load failed; falling back to plain completion"
    autoload -Uz compinit
    mkdir -p -- "${ZSH_COMPDUMP:h}"
    compinit -C -d "$ZSH_COMPDUMP"
  fi
else
  print -u2 "dotfiles: antidote is not installed; run ./dotfiles apply zsh"
  autoload -Uz compinit
  mkdir -p -- "${ZSH_COMPDUMP:h}"
  compinit -C -d "$ZSH_COMPDUMP"
fi

# fzf-tab wants to own Tab. If it loaded successfully, suppress the normal
# completion menu; otherwise keep the highlighted menu as a fallback.
if (( $+functions[fzf-tab-complete] )); then
  zstyle ':completion:*' menu no
else
  zstyle ':completion:*' menu select
fi
