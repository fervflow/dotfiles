# Fedora aliases.

(( $+commands[dnf] )) || return 0

update() {
  sudo dnf upgrade --refresh "$@"
}

alias dnfclean='sudo dnf autoremove'
