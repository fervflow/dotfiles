#!/usr/bin/env bash
# shellcheck shell=bash
#
# Prompt selection helpers.
#
# The effective prompt is chosen by DOTFILES_PROMPT in
# ~/.config/zsh/local.env. Installing a prompt module does not silently change
# that file; applying the module does, through set_prompt_selection.

prompt_env_file() {
  printf '%s/local.env' "${DOTFILES_ZSH_DIR:-$HOME/.config/zsh}"
}

prompt_file_value() {
  local file value
  file=$(prompt_env_file)
  [[ -r $file ]] || return 1
  value=$(awk -F= '
    /^[[:space:]]*(export[[:space:]]+)?DOTFILES_PROMPT=/ {
      sub(/^[[:space:]]*(export[[:space:]]+)?DOTFILES_PROMPT=/, "")
      print
    }
  ' "$file" | tail -n 1)
  [[ -n $value ]] || return 1
  printf '%s\n' "$value"
}

prompt_default() {
  if (( ${IS_BRAZO_NATIVE:-0} )); then
    printf 'starship\n'
  else
    printf 'ohmyposh\n'
  fi
}

prompt_selection_status() {
  local file value env_value effective default
  file=$(prompt_env_file)
  value=$(prompt_file_value || true)
  env_value=${DOTFILES_PROMPT:-}
  default=$(prompt_default)
  effective=${env_value:-${value:-$default}}

  printf 'Prompt file: %s\n' "$file"
  if [[ -n $value ]]; then
    printf 'File value:   %s\n' "$value"
  else
    printf 'File value:   (not set; default is %s)\n' "$default"
  fi
  if [[ -n $env_value ]]; then
    printf 'Environment:  %s (overrides the file)\n' "$env_value"
  else
    printf 'Environment:  (not exported)\n'
  fi
  printf 'Next shell:   %s\n' "$effective"
}

set_prompt_selection() {
  local value=$1 file tmp
  case $value in
    starship|ohmyposh|none) ;;
    omp) value=ohmyposh ;;
    *)
      error "unknown prompt: $value (use ohmyposh, starship or none)"
      return 1
      ;;
  esac

  file=$(prompt_env_file)
  info "Selecting prompt: $value"

  if (( DRY_RUN )); then
    printf '  would set DOTFILES_PROMPT=%s in %s\n' "$value" "$file"
    return 0
  fi

  run mkdir -p -- "$(dirname -- "$file")"

  if [[ -f $file ]]; then
    tmp=$(mktemp)
    awk '
      /^[[:space:]]*(export[[:space:]]+)?DOTFILES_PROMPT=/ { next }
      { print }
    ' "$file" > "$tmp"

    if [[ -s $tmp ]] && [[ -n $(tail -c 1 -- "$tmp") ]]; then
      printf '\n' >> "$tmp"
    fi
    printf 'DOTFILES_PROMPT=%s\n' "$value" >> "$tmp"

    if cmp -s -- "$tmp" "$file"; then
      rm -f -- "$tmp"
      ok "DOTFILES_PROMPT is already $value"
      return 0
    fi

    state_init
    backup_path "$file" >/dev/null
    run mv -- "$tmp" "$file"
    rm -f -- "$tmp"
  else
    printf 'DOTFILES_PROMPT=%s\n' "$value" > "$file"
  fi

  ok "DOTFILES_PROMPT set to $value"
  printf '  Run `exec zsh` or open a new terminal to activate it.\n'
}
