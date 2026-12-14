# Login-shell zsh, only if someone explicitly starts zsh as a login shell.
# Omarchy keeps bash as the login shell, so this is usually unused.

if [[ -r /usr/share/omarchy/default/bash/env-bootstrap ]]; then
  source /usr/share/omarchy/default/bash/env-bootstrap
elif [[ -r $HOME/.local/share/omarchy/default/bash/env-bootstrap ]]; then
  source "$HOME/.local/share/omarchy/default/bash/env-bootstrap"
fi
