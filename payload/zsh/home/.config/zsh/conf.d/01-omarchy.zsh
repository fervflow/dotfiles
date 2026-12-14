# Omarchy integration.
#
# This file is intentionally small: Omarchy owns its environment, while this
# repository owns the zsh layer. The only hard integration point is
# env-bootstrap, which puts OMARCHY_PATH, the mise wrappers and the user-level
# tool paths into the environment.
#
# Set DOTFILES_OMARCHY_SHARED=1 in local.zsh if you also want to source the
# optional omarchy-zsh shared aliases/functions. It is off by default so this
# configuration keeps working on Fedora, Debian and plain Arch.

if [[ -d /usr/share/omarchy || -n ${OMARCHY_PATH:-} ]]; then
  typeset -g DOTFILES_OMARCHY=1

  if [[ -r /usr/share/omarchy/default/bash/env-bootstrap ]]; then
    source /usr/share/omarchy/default/bash/env-bootstrap
  fi

  if [[ ${DOTFILES_OMARCHY_SHARED:-0} == 1 && -d /usr/share/omarchy-zsh/shell ]]; then
    [[ -r /usr/share/omarchy-zsh/shell/envs ]] && source /usr/share/omarchy-zsh/shell/envs
    [[ -r /usr/share/omarchy-zsh/shell/aliases ]] && source /usr/share/omarchy-zsh/shell/aliases
    [[ -r /usr/share/omarchy-zsh/shell/functions ]] && source /usr/share/omarchy-zsh/shell/functions
  fi
fi
