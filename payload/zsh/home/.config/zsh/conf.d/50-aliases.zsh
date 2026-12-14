# Aliases and small functions.
#
# Platform-specific aliases are sourced first; the personal eza aliases at the
# bottom are loaded last so they win, as requested.

# ---------------------------------------------------------------------------
# Common
# ---------------------------------------------------------------------------

alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'

if (( $+commands[nvim] )); then
  alias vim=nvim
fi

open() (
  xdg-open "$@" >/dev/null 2>&1 &
)

compress() {
  tar -czf "${1%/}.tar.gz" "${1%/}"
}

alias decompress='tar -xzf'

if (( $+commands[zoxide] )); then
  zd() {
    if (( $# == 0 )); then
      builtin cd ~ || return
    elif [[ -d $1 ]]; then
      builtin cd "$1" || return
    else
      if ! z "$@"; then
        print -u2 "Error: Directory not found"
        return 1
      fi
      printf '\U000F17A9 '
      pwd
    fi
  }
  alias cd=zd
fi

# ---------------------------------------------------------------------------
# Platform
# ---------------------------------------------------------------------------

if [[ -r /etc/os-release ]]; then
  . /etc/os-release
  case " ${ID:-} ${ID_LIKE:-} " in
    *" arch "*|*" cachyos "*)
      [[ -r $DOTFILES_ZSH_DIR/platform/arch.zsh ]] && source "$DOTFILES_ZSH_DIR/platform/arch.zsh"
      ;;
    *" debian "*|*" ubuntu "*)
      [[ -r $DOTFILES_ZSH_DIR/platform/debian.zsh ]] && source "$DOTFILES_ZSH_DIR/platform/debian.zsh"
      ;;
    *" fedora "*|*" rhel "*)
      [[ -r $DOTFILES_ZSH_DIR/platform/fedora.zsh ]] && source "$DOTFILES_ZSH_DIR/platform/fedora.zsh"
      ;;
  esac
fi

if [[ -d /usr/share/omarchy || -n ${OMARCHY_PATH:-} ]]; then
  [[ -r $DOTFILES_ZSH_DIR/platform/omarchy.zsh ]] && source "$DOTFILES_ZSH_DIR/platform/omarchy.zsh"
fi

# ---------------------------------------------------------------------------
# Personal eza aliases (last, so these are the ones that win)
# ---------------------------------------------------------------------------

if (( $+commands[eza] )); then
  alias l='eza -lh --color=always --group-directories-first --icons=always'
  alias ls='eza -a --color=always --group-directories-first --icons=always'
  alias ll='eza -alh --color=always --group-directories-first --icons=always'
  alias lt='eza -aT --color=always --group-directories-first --icons=always'
  alias l.="eza -a | grep -e '^\.'"
fi
