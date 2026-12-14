# Shell behavior and history.
#
# These are the zsh equivalents of the old Bash settings. Bash-only variables
# such as HISTCONTROL, HISTIGNORE and PROMPT_COMMAND are deliberately absent.

HISTFILE=${HISTFILE:-$HOME/.zsh_history}
HISTSIZE=100000
SAVEHIST=100000

setopt append_history
setopt share_history
setopt inc_append_history
setopt hist_ignore_dups
setopt hist_ignore_all_dups
setopt hist_save_no_dups
setopt hist_find_no_dups
setopt hist_ignore_space
setopt hist_reduce_blanks
setopt hist_verify
setopt hist_fcntl_lock

setopt auto_cd
setopt auto_pushd
setopt pushd_ignore_dups
setopt extended_glob
setopt interactive_comments
setopt complete_in_word
setopt always_to_end
setopt no_beep
setopt no_flow_control

KEYTIMEOUT=1

# A zsh replacement for the old Bash HISTIGNORE. Returning non-zero tells zsh
# not to save the line. Keep the list short; use a leading space for one-offs.
zshaddhistory() {
  local line=${1%%$'\n'}

  case $line in
    exit|clear|history|pwd|q|bg|fg|c) return 1 ;;
    *' --help') return 1 ;;
  esac

  return 0
}

# Static ANSI sequences are faster and safer than two tput subshells at every
# startup, and they do not depend on TERM being set.
export LESS_TERMCAP_mb=$'\e[1;31m'
export LESS_TERMCAP_md=$'\e[1;32m'
export LESS_TERMCAP_me=$'\e[0m'
export LESS_TERMCAP_se=$'\e[0m'
export LESS_TERMCAP_so=$'\e[1;44;33m'
export LESS_TERMCAP_ue=$'\e[0m'
export LESS_TERMCAP_us=$'\e[1;32m'
