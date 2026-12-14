# Arch Linux / CachyOS aliases.
# Omarchy's overlay is sourced after this file and wins where it needs to.

(( $+commands[pacman] )) || return 0

alias rmpkg='sudo pacman -Rsn'
alias cleanch='sudo pacman -Scc'
alias jctl='journalctl -p 3 -xb'

update() {
  sudo pacman -Syu "$@"
}

fixpacman() {
  local reply

  if pgrep -x pacman >/dev/null 2>&1; then
    print -u2 "pacman is running; refusing to remove its lock file"
    return 1
  fi

  if [[ ! -e /var/lib/pacman/db.lck ]]; then
    print "No pacman lock file found."
    return 0
  fi

  print -u2 "Removing /var/lib/pacman/db.lck can corrupt a partial transaction."
  read -q "reply?Remove the lock file? [y/N] " || return 0
  print
  sudo rm -- /var/lib/pacman/db.lck
}

cleanup() {
  local -a orphaned
  local reply

  orphaned=(${(f)"$(pacman -Qtdq 2>/dev/null)"})
  if (( ${#orphaned} == 0 )); then
    print "No orphaned packages."
    return 0
  fi

  print -l -- $orphaned
  read -q "reply?Remove these orphaned packages? [y/N] " || return 0
  print
  sudo pacman -Rsn -- $orphaned
}

if (( $+commands[expac] )); then
  alias big="expac -H M '%m\t%n' | sort -h | nl"
  alias rip="expac --timefmt='%Y-%m-%d %T' '%l\t%n %v' | sort | tail -200 | nl"
fi

if (( $+commands[hwinfo] )); then
  alias hw='hwinfo --short'
fi

if (( $+commands[pacman] )); then
  alias gitpkg='pacman -Q | grep -i "\-git" | wc -l'
fi

if [[ -x /usr/bin/grub-mkconfig && -d /boot/grub ]]; then
  alias grubup='sudo grub-mkconfig -o /boot/grub/grub.cfg'
fi

if (( $+commands[cachyos-rate-mirrors] )); then
  alias mirror='sudo cachyos-rate-mirrors'
fi
