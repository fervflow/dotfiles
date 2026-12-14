# Completion setup.
#
# compinit itself is deferred by ez-compinit (loaded from plugins.txt) so that
# zsh-completions, the vendored _omarchy completion and fzf-tab are all on
# fpath before the completion system is initialized.

fpath=("$DOTFILES_ZSH_DIR/completions" $fpath)

if [[ -z ${LS_COLORS:-} ]] && (( $+commands[dircolors] )); then
  eval "$(dircolors -b)"
fi

zmodload zsh/complist 2>/dev/null || true

export ZSH_COMPDUMP="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompdump-${ZSH_VERSION}"
# Run compinit normally (not -C). A cached dump generated with an
# incomplete fpath can omit base completers such as _complete and _ignored,
# which then fail as "command not found" on Tab. The dump is still reused;
# ez-compinit compiles it in the background.
zstyle ':plugin:ez-compinit' compstyle off

zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|=* l:|=*'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' menu select
zstyle ':completion:*' match-hidden-files off
zstyle ':completion:*' list-prompt ''
zstyle ':completion:*' select-prompt ''
zstyle ':completion:*' group-name ''
zstyle ':completion:*:descriptions' format '%F{yellow}%d%f'
zstyle ':completion:*' use-cache on
zstyle ':completion:*' cache-path "${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompcache"

if (( $+commands[eza] )); then
  zstyle ':fzf-tab:complete:cd:*' fzf-preview \
    'eza -alh --color=always --group-directories-first --icons=always --no-permissions --no-user --no-time $realpath'
  zstyle ':fzf-tab:complete:__zoxide_z:*' fzf-preview \
    'eza -alh --color=always --group-directories-first --icons=always --no-permissions --no-user --no-time $realpath'
else
  zstyle ':fzf-tab:complete:cd:*' fzf-preview 'ls -lah --color=always $realpath'
  zstyle ':fzf-tab:complete:__zoxide_z:*' fzf-preview 'ls -lah --color=always $realpath'
fi
