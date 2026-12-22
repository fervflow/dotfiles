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
# shellcheck source=../lib/prompt.sh
source "$ROOT/lib/prompt.sh"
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
cp "$HOME/.append" "$HOME/.append.after1"
append_block "$HOME/.append" testmod marker $'# content\nstuff' >/dev/null
check "append is byte-idempotent" cmp -s "$HOME/.append.after1" "$HOME/.append"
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

# --- root wrapper ----------------------------------------------------------

check "root wrapper forwards --version" bash -c \
  "'$ROOT/dotfiles' --version | grep -q '^dotfiles '"

# --- module metadata -------------------------------------------------------

check "module list includes mise" bash -c \
  "'$ROOT/bin/dotfiles' list --no-color | grep -q '^mise '"
check "plan mise is read-only" bash -c \
  "'$ROOT/bin/dotfiles' plan mise --no-color >/dev/null"
module_load zsh
check "zsh requires eza" eval '[[ " ${MODULE_REQUIRES[*]} " == *" eza "* ]]'
check "zsh requires zoxide" eval '[[ " ${MODULE_REQUIRES[*]} " == *" zoxide "* ]]'
check "zsh debian packages include eza and zoxide" eval \
  '[[ " ${MODULE_PACKAGES_DEBIAN[*]} " == *" eza "* && " ${MODULE_PACKAGES_DEBIAN[*]} " == *" zoxide "* ]]'
module_load keyd
IS_PROOT=1
check_not "keyd is skipped under proot" module_supported
IS_PROOT=0

# --- mise binary path ------------------------------------------------------

mkdir -p "$TMP/bin"
printf '#!/bin/sh\necho mise 0.0-test\n' > "$TMP/bin/mise"
chmod +x "$TMP/bin/mise"
printf '1\tmise\tmeta\thttps://mise.run\t%s\t-\t-\n' "$HOME/.local/bin/mise" >> "$MANIFEST_FILE"
module_load mise
module_apply >/dev/null
check "mise records the binary found on PATH" bash -c \
  "awk -F'\t' -v t='$TMP/bin/mise' '\$2==\"mise\" && \$5==t {found=1} END{exit !found}' '$MANIFEST_FILE'"
check "mise apply drops the stale ~/.local/bin entry" bash -c \
  "! awk -F'\t' -v t='$HOME/.local/bin/mise' '\$2==\"mise\" && \$5==t {found=1} END{exit !found}' '$MANIFEST_FILE'"
check "mise status is applied" bash -c \
  "'$ROOT/bin/dotfiles' status | grep -Eq '^mise +applied'"

# --- Brazo Native platform defaults ---------------------------------------

IS_BRAZO_NATIVE=1
module_load prompt-starship
check "Brazo Native defaults to prompt-starship" test "$MODULE_DEFAULT" = 1
module_load prompt-omp
check "Brazo Native does not default to prompt-omp" test "$MODULE_DEFAULT" = 0
module_load keyd
check_not "keyd is skipped under Brazo Native" module_supported
check "Brazo Native default prompt is starship" test "$(prompt_default)" = starship
IS_BRAZO_NATIVE=0
module_load prompt-omp
check "other platforms still default to prompt-omp" test "$MODULE_DEFAULT" = 1
module_load prompt-starship
check "other platforms do not default to prompt-starship" test "$MODULE_DEFAULT" = 0
check "other platforms default prompt is ohmyposh" test "$(prompt_default)" = ohmyposh

# --- terminal-kitty --------------------------------------------------------

mkdir -p "$HOME/.config/kitty"
printf 'include ~/.local/state/omarchy/current/theme/kitty.conf\n' > "$HOME/.config/kitty/kitty.conf"
"$ROOT/bin/dotfiles" apply terminal-kitty >/dev/null
check "kitty fragment is linked" test -L "$HOME/.config/kitty/fer.conf"
check "kitty include block is applied" grep -q 'dotfiles:terminal-kitty:fer' "$HOME/.config/kitty/kitty.conf"
"$ROOT/bin/dotfiles" apply terminal-kitty >/dev/null
check "kitty block is idempotent" test "$(grep -c '^# >>> dotfiles:terminal-kitty:fer >>>$' "$HOME/.config/kitty/kitty.conf")" = 1
"$ROOT/bin/dotfiles" remove terminal-kitty >/dev/null
check_not "kitty include block is removed" grep -q 'dotfiles:terminal-kitty:fer' "$HOME/.config/kitty/kitty.conf"
check "kitty theme include survives removal" grep -q '^include ~/.local/state/omarchy/current/theme/kitty.conf$' "$HOME/.config/kitty/kitty.conf"
check_not "kitty fragment link is removed" test -L "$HOME/.config/kitty/fer.conf"

# A platform installer (brazo) owns the palette include; dotfiles must preserve
# it and append the personal fragment after it.
printf 'include ~/.config/kitty/brazo-theme.conf\n' > "$HOME/.config/kitty/kitty.conf"
"$ROOT/bin/dotfiles" apply terminal-kitty >/dev/null
check "platform kitty include is preserved" grep -q '^include ~/.config/kitty/brazo-theme.conf$' "$HOME/.config/kitty/kitty.conf"
check "personal kitty include follows the platform include" bash -c \
  "awk '/include ~\\/.config\\/kitty\\/brazo-theme.conf/{p=NR} /dotfiles:terminal-kitty:fer/{f=NR} END{exit !(p && f && p < f)}' '$HOME/.config/kitty/kitty.conf'"
"$ROOT/bin/dotfiles" remove terminal-kitty >/dev/null
check "platform kitty include survives removal" grep -q '^include ~/.config/kitty/brazo-theme.conf$' "$HOME/.config/kitty/kitty.conf"

# --- terminal-alacritty ----------------------------------------------------

mkdir -p "$HOME/.config/alacritty"
printf '# platform palette\n' > "$HOME/.config/alacritty/theme.toml"
old_omarchy=$IS_OMARCHY
IS_OMARCHY=0
module_load terminal-alacritty
module_apply >/dev/null
check "alacritty personal imports are linked" test -L "$HOME/.config/alacritty/fer.toml"
check "platform alacritty theme is imported first" bash -c \
  "awk '/theme.toml/{t=NR} /fer.toml/{f=NR} END{exit !(t && f && t < f)}' '$HOME/.config/alacritty/alacritty.toml'"
remove_module terminal-alacritty >/dev/null
IS_OMARCHY=$old_omarchy
check "platform alacritty theme survives removal" test -f "$HOME/.config/alacritty/theme.toml"
check_not "alacritty personal config is removed" test -e "$HOME/.config/alacritty/alacritty.toml"

# --- repository shape ------------------------------------------------------

check "legacy root config tree is gone" test ! -e "$ROOT/.config"
check "legacy scripts tree is gone" test ! -e "$ROOT/scripts"
check "legacy user-scripts tree is gone" test ! -e "$ROOT/user-scripts"
check "legacy user-services tree is gone" test ! -e "$ROOT/user-services"
check_not "README no longer names the old slate installer" grep -qi 'slate' "$ROOT/README.md"

# --- git -------------------------------------------------------------------

mkdir -p "$HOME/.config/git"
printf '[user]\n\tname = Local\n' > "$HOME/.config/git/config"
"$ROOT/bin/dotfiles" apply git >/dev/null
check "git personal config is linked" test -L "$HOME/.config/git/fer.gitconfig"
check "git include block is applied" grep -q 'dotfiles:git:include' "$HOME/.config/git/config"
"$ROOT/bin/dotfiles" remove git >/dev/null
check_not "git include block is removed" grep -q 'dotfiles:git:include' "$HOME/.config/git/config"
check "git local config survives removal" grep -q 'Local' "$HOME/.config/git/config"

# --- prompt selection ------------------------------------------------------

mkdir -p "$HOME/.config/zsh"
printf 'export FOO=bar\nDOTFILES_PROMPT=none\n' > "$HOME/.config/zsh/local.env"
"$ROOT/bin/dotfiles" prompt starship >/dev/null
check "prompt command selects starship" grep -q '^DOTFILES_PROMPT=starship$' "$HOME/.config/zsh/local.env"
check "prompt command preserves other local settings" grep -q '^export FOO=bar$' "$HOME/.config/zsh/local.env"
check "prompt command removes duplicate selector" test "$(grep -c '^DOTFILES_PROMPT=' "$HOME/.config/zsh/local.env")" = 1
"$ROOT/bin/dotfiles" prompt starship >/dev/null
check "prompt selection is idempotent" test "$(grep -c '^DOTFILES_PROMPT=starship$' "$HOME/.config/zsh/local.env")" = 1
check "prompt status reports the file value" grep -q 'File value:   starship' <("$ROOT/bin/dotfiles" prompt status)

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
