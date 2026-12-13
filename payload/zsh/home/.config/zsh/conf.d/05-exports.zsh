# Environment and PATH.
#
# Keep this file idempotent: login shells, nested shells and the bash bridge
# can all reach it. `typeset -U path` makes the tied PATH array duplicate-free.

typeset -U path

_dotfiles_path_add() {
  local dir=$1 where=${2:-front}
  [[ -d $dir ]] || return 0
  case ":$PATH:" in
    *":$dir:"*) return 0 ;;
  esac
  if [[ $where == front ]]; then
    path=("$dir" "${path[@]}")
  else
    path+=("$dir")
  fi
}

# User-level tools. Omarchy's env-bootstrap already appends ~/.local/bin and
# the mise shims; the duplicate check above keeps repeated sourcing harmless.
_dotfiles_path_add "$HOME/.local/bin" back

# proot cannot hard-link, so tools that try to save space (uv, pip-style
# installers) must copy. Set this in the guest shell as well as the installer.
if [[ -n ${PD_CONTAINER:-} || -n ${PROOT_TMP_DIR:-} ]] || [[ $(uname -r 2>/dev/null) == *PRoot* ]]; then
  export UV_LINK_MODE="${UV_LINK_MODE:-copy}"
fi

# Android development, only when the SDK actually exists.
if [[ -d $HOME/Android/Sdk ]]; then
  export ANDROID_HOME="$HOME/Android/Sdk"
  _dotfiles_path_add "$ANDROID_HOME/tools" back
  _dotfiles_path_add "$ANDROID_HOME/tools/bin" back
  _dotfiles_path_add "$ANDROID_HOME/platform-tools" back
fi

_dotfiles_path_add "$HOME/.pub-cache/bin" back
_dotfiles_path_add "$HOME/.local/share/JetBrains/Toolbox/scripts" back

# Preserve Omarchy's editor integration when it is available; otherwise use
# Neovim. An explicitly exported EDITOR always wins.
if [[ -z ${EDITOR:-} ]]; then
  if (( $+commands[omarchy-launch-editor] )); then
    export EDITOR='omarchy-launch-editor --inline'
  elif (( $+commands[nvim] )); then
    export EDITOR=nvim
  else
    export EDITOR=vi
  fi
fi

export SUDO_EDITOR="${SUDO_EDITOR:-$EDITOR}"

# Bat-based man pages, matching Omarchy's bash environment. Do not override
# an existing MANPAGER.
if [[ -z ${BAT_THEME:-} ]]; then
  export BAT_THEME=ansi
fi

if [[ -z ${MANPAGER:-} ]] && (( $+commands[bat] )) && (( $+commands[col] )); then
  export MANPAGER="sh -c 'col -bx | bat -l man -p'"
  export MANROFFOPT="-c"
fi

unset -f _dotfiles_path_add
