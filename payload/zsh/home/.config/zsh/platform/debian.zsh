# Debian / Ubuntu aliases.

(( $+commands[apt] )) || return 0

update() {
  sudo apt update && sudo apt upgrade "$@"
}

alias aptup='sudo apt update'
alias aptupg='sudo apt upgrade'
alias aptclean='sudo apt autoremove --purge'
