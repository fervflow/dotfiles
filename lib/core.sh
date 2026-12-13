#!/usr/bin/env bash
# shellcheck shell=bash
#
# Shared helpers for the dotfiles installer.

if [[ -t 1 && -z ${NO_COLOR:-} ]]; then
  C_RESET=$'\033[0m'
  C_BOLD=$'\033[1m'
  C_BLUE=$'\033[1;34m'
  C_GREEN=$'\033[1;32m'
  C_YELLOW=$'\033[1;33m'
  C_RED=$'\033[1;31m'
  C_DIM=$'\033[2m'
else
  C_RESET=""
  C_BOLD=""
  C_BLUE=""
  C_GREEN=""
  C_YELLOW=""
  C_RED=""
  C_DIM=""
fi

DRY_RUN=${DRY_RUN:-0}
FORCE=${FORCE:-0}
YES=${YES:-0}
INSTALL_DEPS=${INSTALL_DEPS:-0}
ALLOW_SYSTEM=${ALLOW_SYSTEM:-0}
VERBOSE=${VERBOSE:-0}
DOTFILES_SKIP_DEPS=${DOTFILES_SKIP_DEPS:-0}
DOTFILES_NO_SUDO=${DOTFILES_NO_SUDO:-0}

if [[ $DOTFILES_NO_SUDO == 1 ]]; then
  DOTFILES_SUDO=""
else
  DOTFILES_SUDO=${DOTFILES_SUDO:-sudo}
fi

disable_colors() {
  C_RESET=""
  C_BOLD=""
  C_BLUE=""
  C_GREEN=""
  C_YELLOW=""
  C_RED=""
  C_DIM=""
}

log() { printf '%s\n' "$*"; }
info() { printf '%s==>%s %s\n' "$C_BLUE" "$C_RESET" "$*"; }
ok() { printf '%sOK%s %s\n' "$C_GREEN" "$C_RESET" "$*"; }
warn() { printf '%sWARN%s %s\n' "$C_YELLOW" "$C_RESET" "$*" >&2; }
error() { printf '%sERROR%s %s\n' "$C_RED" "$C_RESET" "$*" >&2; }
die() { error "$*"; exit 1; }

have() { command -v -- "$1" >/dev/null 2>&1; }
is_tty() { [[ -t 0 && -t 1 ]]; }

run() {
  if (( DRY_RUN )); then
    printf '%s[plan]%s' "$C_DIM" "$C_RESET"
    printf ' %q' "$@"
    printf '\n'
    return 0
  fi

  if (( VERBOSE )); then
    printf '+'
    printf ' %q' "$@"
    printf '\n'
  fi

  "$@"
}

run_root() {
  if [[ -n ${DOTFILES_SUDO:-} ]] && have "$DOTFILES_SUDO"; then
    run "$DOTFILES_SUDO" "$@"
  else
    run "$@"
  fi
}

run_shell() {
  local command=$1
  if (( DRY_RUN )); then
    printf '%s[plan]%s %s\n' "$C_DIM" "$C_RESET" "$command"
    return 0
  fi
  if (( VERBOSE )); then printf '+ %s\n' "$command"; fi
  bash -lc "$command"
}

confirm() {
  local prompt=$1 default=${2:-no} reply
  if (( YES )); then
    return 0
  fi
  if ! is_tty; then
    return 1
  fi

  if [[ $default == yes ]]; then
    prompt+=" [Y/n] "
  else
    prompt+=" [y/N] "
  fi

  read -r -p "$prompt" reply || return 1
  reply=${reply:-$default}
  case $reply in
    y|Y|yes|YES) return 0 ;;
    *) return 1 ;;
  esac
}

ask() {
  local prompt=$1 default=${2:-} reply
  if ! is_tty; then
    printf '%s\n' "$default"
    return 0
  fi

  if [[ -n $default ]]; then
    read -r -p "$prompt [$default] " reply || reply=""
    printf '%s\n' "${reply:-$default}"
  else
    read -r -p "$prompt " reply || reply=""
    printf '%s\n' "$reply"
  fi
}

state_init() {
  STATE_DIR=${DOTFILES_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles}
  BACKUP_ROOT="$STATE_DIR/backups"
  MANIFEST_FILE="$STATE_DIR/manifest.tsv"
  LOG_DIR="$STATE_DIR/logs"

  if (( ! DRY_RUN )); then
    mkdir -p -- "$BACKUP_ROOT" "$LOG_DIR"
    [[ -f $MANIFEST_FILE ]] || : > "$MANIFEST_FILE"
  fi
}

acquire_lock() {
  (( DRY_RUN )) && return 0
  state_init

  if have flock; then
    STATE_LOCK="$STATE_DIR/lock"
    exec 9>"$STATE_LOCK"
    flock -n 9 || die "another dotfiles run is already in progress"
  fi
}

backup_session_init() {
  if [[ -z ${BACKUP_SESSION:-} ]]; then
    BACKUP_SESSION=$(date +%Y%m%d-%H%M%S)-$$
  fi
}

backup_path() {
  local target=$1 rel dest suffix
  LAST_BACKUP=""

  if [[ ! -e $target && ! -L $target ]]; then
    return 0
  fi

  backup_session_init
  rel=${target#/}
  dest="$BACKUP_ROOT/$BACKUP_SESSION/$rel"

  suffix=1
  while [[ -e $dest || -L $dest ]]; do
    dest="$BACKUP_ROOT/$BACKUP_SESSION/$rel.$suffix"
    ((suffix++))
  done

  run mkdir -p -- "$(dirname -- "$dest")"
  run cp -a -- "$target" "$dest"
  LAST_BACKUP=$dest
  printf '%s\n' "$dest"
}
