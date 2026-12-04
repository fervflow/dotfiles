MODULE_NAME=bash-bridge
MODULE_ORDER=20
MODULE_DESC="Launch zsh from interactive bash while keeping bash as login shell"
MODULE_DEFAULT=1
MODULE_REQUIRES=(zsh)
MODULE_PACKAGES_ARCH=(zsh)
MODULE_PACKAGES_DEBIAN=(zsh)
MODULE_PACKAGES_FEDORA=(zsh)
MODULE_OMARCHY=safe

module_apply() {
  local content
  content=$(cat <<'EOF'
# Launch zsh as the interactive shell, but keep bash as the login shell.
# This is the Omarchy-safe pattern: do not use chsh.
if [[ $- == *i* ]] && [[ -z ${DOTFILES_NO_ZSH:-} ]] && command -v zsh >/dev/null 2>&1; then
  if [[ $(ps -o comm= -p "$PPID" 2>/dev/null) != zsh ]] &&
     [[ -z ${BASH_EXECUTION_STRING:-} ]] &&
     [[ ${SHLVL:-0} == 1 ]]; then
    exec zsh
  fi
fi
EOF
)

  append_block "$HOME/.bashrc" bash-bridge shell "$content" || return 1
}
