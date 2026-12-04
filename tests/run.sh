#!/usr/bin/env bash
# shellcheck shell=bash
#
# Installer tests. They use a temporary HOME and never touch the real config.

set -Eeuo pipefail

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
TMP=$(mktemp -d)
trap 'rm -rf -- "$TMP"' EXIT

export HOME="$TMP/home"
export XDG_DATA_HOME="$TMP/data"
export XDG_STATE_HOME="$TMP/state"
export DOTFILES_STATE_DIR="$XDG_STATE_HOME/dotfiles"
mkdir -p "$HOME" "$XDG_DATA_HOME" "$XDG_STATE_HOME"

# Keep the real zsh path for syntax checks before the fake one is prepended.
REAL_ZSH=$(command -v zsh || true)

# Fake zsh and Antidote so module checks pass without touching the host.
mkdir -p "$TMP/bin" "$XDG_DATA_HOME/antidote"
printf '#!/bin/sh\nexit 0\n' > "$TMP/bin/zsh"
chmod +x "$TMP/bin/zsh"
printf '# fake antidote\n' > "$XDG_DATA_HOME/antidote/antidote.zsh"
export PATH="$TMP/bin:$PATH"

ROOT_DIR=$ROOT
export ROOT_DIR
# shellcheck source=../lib/core.sh
source "$ROOT/lib/core.sh"
# shellcheck source=../lib/os.sh
source "$ROOT/lib/os.sh"
# shellcheck source=../lib/manifest.sh
source "$ROOT/lib/manifest.sh"
# shellcheck source=../lib/deploy.sh
source "$ROOT/lib/deploy.sh"
# shellcheck source=../lib/modules.sh
source "$ROOT/lib/modules.sh"

state_init
backup_session_init

pass=0
fail=0

check() {
  local description=$1
  shift
  if "$@"; then
    printf 'ok   %s\n' "$description"
    pass=$((pass + 1))
  else
    printf 'FAIL %s\n' "$description" >&2
    fail=$((fail + 1))
  fi
}

check_not() {
  local description=$1
  shift
  if "$@"; then
    printf 'FAIL %s\n' "$description" >&2
    fail=$((fail + 1))
  else
    printf 'ok   %s\n' "$description"
    pass=$((pass + 1))
  fi
}

# --- link_file -------------------------------------------------------------

mkdir -p "$TMP/payload"
printf 'payload\n' > "$TMP/payload/file"
link_file "$TMP/payload/file" "$HOME/.file" test >/dev/null
check "link creates a symlink" test -L "$HOME/.file"
check "link points at payload" test "$(readlink -f "$HOME/.file")" = "$(readlink -f "$TMP/payload/file")"
check "manifest records the link" grep -q $'test\tlink' "$MANIFEST_FILE"

# Re-apply is idempotent and does not duplicate the manifest entry.
before=$(wc -l < "$MANIFEST_FILE")
before_sum=$(sha256sum "$MANIFEST_FILE" | awk '{print $1}')
link_file "$TMP/payload/file" "$HOME/.file" test >/dev/null
after=$(wc -l < "$MANIFEST_FILE")
after_sum=$(sha256sum "$MANIFEST_FILE" | awk '{print $1}')
check "link is idempotent" test "$before" = "$after"
check "re-apply does not rewrite the manifest" test "$before_sum" = "$after_sum"

# --- conflicts and --force -------------------------------------------------

printf 'real file\n' > "$HOME/.conflict"
check_not "conflict is refused" link_file "$TMP/payload/file" "$HOME/.conflict" test
check "conflict leaves the file intact" test "$(cat "$HOME/.conflict")" = "real file"

FORCE=1
link_file "$TMP/payload/file" "$HOME/.conflict" test >/dev/null
FORCE=0
check "force replaces with a symlink" test -L "$HOME/.conflict"
check "force creates a backup" test -n "$(find "$BACKUP_ROOT" -type f -name '.conflict' -print -quit)"

# --- append_block ----------------------------------------------------------

printf 'line one\nline two\n' > "$HOME/.append"
append_block "$HOME/.append" testmod marker $'# content\nstuff' >/dev/null
append_block "$HOME/.append" testmod marker $'# content\nstuff' >/dev/null
check "append block exists once" test "$(grep -c '^# >>> dotfiles:testmod:marker >>>$' "$HOME/.append")" = 1
check "append preserves original content" grep -q '^line one$' "$HOME/.append"
remove_block "$HOME/.append" testmod marker >/dev/null
check_not "remove_block removes the block" grep -q 'dotfiles:testmod:marker' "$HOME/.append"
check "remove_block preserves original content" grep -q '^line two$' "$HOME/.append"

# --- plan is a dry run -----------------------------------------------------

before_files=$(find "$HOME" -mindepth 1 -maxdepth 3 -type f | wc -l)
"$ROOT/bin/dotfiles" plan zsh bash-bridge >/dev/null
after_files=$(find "$HOME" -mindepth 1 -maxdepth 3 -type f | wc -l)
check "plan does not create home files" test "$before_files" = "$after_files"

# --- module apply/remove ---------------------------------------------------

"$ROOT/bin/dotfiles" apply bash-bridge >/dev/null
check "bash bridge block is applied" grep -q 'dotfiles:bash-bridge:shell' "$HOME/.bashrc"
"$ROOT/bin/dotfiles" remove bash-bridge >/dev/null
check_not "bash bridge block is removed" grep -q 'dotfiles:bash-bridge:shell' "$HOME/.bashrc"

# --- syntax ----------------------------------------------------------------

while IFS= read -r -d '' file; do
  check "bash syntax: ${file#"$ROOT"/}" bash -n "$file"
done < <(find "$ROOT/lib" "$ROOT/modules" "$ROOT/bin" -type f -name '*.sh' -print0)

if [[ -n $REAL_ZSH ]]; then
  while IFS= read -r -d '' file; do
    check "zsh syntax: ${file#"$ROOT"/}" "$REAL_ZSH" -n "$file"
  done < <(find "$ROOT/payload/zsh" -type f \( -name '*.zsh' -o -name '.zshrc' -o -name '.zprofile' \) -print0)
else
  printf 'skip zsh syntax (zsh not installed)\n'
fi

printf '\n%d passed, %d failed\n' "$pass" "$fail"
(( fail == 0 ))
