#!/usr/bin/env bash
# shellcheck shell=bash
#
# Deployment primitives. Each primitive writes to the manifest only after the
# operation succeeds. No primitive uses stow or `--adopt`.

_symlink_matches() {
  local target=$1 source=$2 target_real source_real
  [[ -L $target ]] || return 1
  target_real=$(readlink -f -- "$target" 2>/dev/null) || return 1
  source_real=$(readlink -f -- "$source" 2>/dev/null) || return 1
  [[ $target_real == "$source_real" ]]
}

_relative_link() {
  local source=$1 target=$2
  realpath --relative-to="$(dirname -- "$target")" -- "$source" 2>/dev/null || printf '%s' "$source"
}

link_file() {
  local source=$1 target=$2 module=$3 backup=""

  if [[ ! -e $source && ! -L $source ]]; then
    error "missing payload: $source"
    return 1
  fi

  if _symlink_matches "$target" "$source"; then
    manifest_record "$module" link "$source" "$target" "" ""
    ok "$target"
    return 0
  fi

  LAST_BACKUP=""
  if [[ -e $target || -L $target ]]; then
    if [[ -d $target && ! -L $target ]]; then
      warn "conflict: $target is a directory; refusing to replace it with a file link"
      return 1
    fi
    if (( FORCE )); then
      backup_path "$target" >/dev/null
      backup=$LAST_BACKUP
      warn "backup $target -> $backup"
      run rm -f -- "$target"
    else
      warn "conflict: $target exists (use --force to back up and replace)"
      return 1
    fi
  fi

  run mkdir -p -- "$(dirname -- "$target")"
  local link_target
  link_target=$(_relative_link "$source" "$target")
  run ln -s -- "$link_target" "$target" || return 1
  manifest_record "$module" link "$source" "$target" "$backup" ""
  ok "link $target -> $link_target"
}

link_tree() {
  local source_root=$1 target_root=$2 module=$3 file rel
  local -a files=()

  if [[ ! -d $source_root ]]; then
    error "missing payload directory: $source_root"
    return 1
  fi

  if [[ -L $target_root ]]; then
    warn "conflict: $target_root is a symlink; refusing to recurse"
    return 1
  fi

  if [[ -e $target_root && ! -d $target_root ]]; then
    warn "conflict: $target_root exists and is not a directory"
    return 1
  fi

  while IFS= read -r -d '' file; do
    files+=("$file")
  done < <(find "$source_root" -type f -print0 | sort -z)

  for file in "${files[@]}"; do
    rel=${file#"$source_root"/}
    link_file "$file" "$target_root/$rel" "$module" || return 1
  done
}


ensure_line() {
  local target=$1 line=$2 module=$3 tmp backup=""

  if [[ -f $target ]] && grep -Fqx -- "$line" "$target"; then
    # Do not record a line we did not add; removal must not delete Omarchy's
    # own include or a user-managed setting.
    ok "$target (line present)"
    return 0
  fi

  if [[ -e $target || -L $target ]]; then
    if [[ -d $target && ! -L $target ]]; then
      warn "conflict: $target is a directory"
      return 1
    fi
    backup_path "$target" >/dev/null
    backup=$LAST_BACKUP
  fi

  tmp=$(mktemp)
  if [[ -f $target ]]; then
    printf '%s\n' "$line" > "$tmp"
    cat -- "$target" >> "$tmp"
  else
    printf '%s\n' "$line" > "$tmp"
  fi

  run mkdir -p -- "$(dirname -- "$target")"
  run mv -- "$tmp" "$target"
  rm -f -- "$tmp"
  manifest_record "$module" line "$target" "$target" "$backup" "$line"
  ok "ensure line in $target"
}

remove_line() {
  local target=$1 line=$2 tmp

  [[ -f $target ]] || return 0
  tmp=$(mktemp)
  awk -v line="$line" '$0 != line' "$target" > "$tmp"
  if cmp -s -- "$tmp" "$target"; then
    rm -f -- "$tmp"
    return 0
  fi
  run mv -- "$tmp" "$target"
  rm -f -- "$tmp"
  ok "remove line from $target"
}

append_block() {
  local target=$1 module=$2 marker=$3 content=$4
  local begin="# >>> dotfiles:${module}:${marker} >>>"
  local end="# <<< dotfiles:${module}:${marker} <<<"
  local tmp backup=""

  tmp=$(mktemp)

  if [[ -f $target ]]; then
    awk -v b="$begin" -v e="$end" '
      $0 == b { skip = 1; next }
      $0 == e { skip = 0; next }
      !skip { print }
    ' "$target" > "$tmp"
  else
    : > "$tmp"
  fi

  # Command substitution strips trailing newlines, so an empty result means
  # the file already ends with one. Use -n to test for a missing newline.
  if [[ -s $tmp ]] && [[ -n $(tail -c 1 -- "$tmp") ]]; then
    printf '\n' >> "$tmp"
  fi
  printf '%s\n%s\n%s\n' "$begin" "$content" "$end" >> "$tmp"

  if [[ -f $target ]] && cmp -s -- "$tmp" "$target"; then
    rm -f -- "$tmp"
    manifest_record "$module" append "$target" "$target" "" "$marker"
    ok "$target (unchanged)"
    return 0
  fi

  LAST_BACKUP=""
  if [[ -e $target || -L $target ]]; then
    backup_path "$target" >/dev/null
    backup=$LAST_BACKUP
  fi

  run mkdir -p -- "$(dirname -- "$target")"
  run mv -- "$tmp" "$target"
  rm -f -- "$tmp"
  manifest_record "$module" append "$target" "$target" "$backup" "$marker"
  ok "append $target"
}

remove_block() {
  local target=$1 module=$2 marker=$3
  local begin="# >>> dotfiles:${module}:${marker} >>>"
  local end="# <<< dotfiles:${module}:${marker} <<<"
  local tmp

  [[ -f $target ]] || return 0

  tmp=$(mktemp)

  awk -v b="$begin" -v e="$end" '
    $0 == b { skip = 1; next }
    $0 == e { skip = 0; next }
    !skip { print }
  ' "$target" > "$tmp"

  if cmp -s -- "$tmp" "$target"; then
    rm -f -- "$tmp"
    return 0
  fi

  run mv -- "$tmp" "$target"
  rm -f -- "$tmp"
  ok "remove block from $target"
}

copy_file() {
  local source=$1 target=$2 module=$3 mode=${4:-0644}
  local backup="" checksum

  if [[ ! -f $source ]]; then
    error "missing payload file: $source"
    return 1
  fi

  if [[ -e $target || -L $target ]]; then
    if cmp -s -- "$source" "$target"; then
      checksum=$(sha256sum -- "$source" | awk '{print $1}')
      manifest_record "$module" copy "$source" "$target" "" "$checksum"
      ok "$target (unchanged)"
      return 0
    fi
    if (( FORCE )); then
      backup_path "$target" >/dev/null
      backup=$LAST_BACKUP
    else
      warn "conflict: $target exists (use --force to back up and replace)"
      return 1
    fi
  fi

  run mkdir -p -- "$(dirname -- "$target")"
  run install -m "$mode" -- "$source" "$target"
  checksum=$(sha256sum -- "$source" | awk '{print $1}')
  manifest_record "$module" copy "$source" "$target" "$backup" "$checksum"
  ok "copy $target"
}

system_copy() {
  local source=$1 target=$2 module=$3 mode=${4:-0644}
  local backup="" checksum

  if (( ! ALLOW_SYSTEM )); then
    error "system change requires --allow-system: $target"
    return 1
  fi

  if [[ ! -f $source ]]; then
    error "missing payload file: $source"
    return 1
  fi

  if (( DRY_RUN )); then
    info "would install system file $target (requires --allow-system)"
    return 0
  fi

  if [[ -e $target ]]; then
    if cmp -s -- "$source" "$target"; then
      checksum=$(sha256sum -- "$source" | awk '{print $1}')
      manifest_record "$module" system "$source" "$target" "" "$checksum"
      ok "$target (unchanged)"
      return 0
    fi
    if ! diff -u -- "$target" "$source"; then
      confirm "Replace $target with $(basename -- "$source")?" || return 1
    fi
    backup_path "$target" >/dev/null
    backup=$LAST_BACKUP
  fi

  run_root install -D -m "$mode" -- "$source" "$target"
  checksum=$(sha256sum -- "$source" | awk '{print $1}')
  manifest_record "$module" system "$source" "$target" "$backup" "$checksum"
  ok "system file $target"
}

unlink_managed() {
  local target=$1 source=$2
  if _symlink_matches "$target" "$source"; then
    run rm -- "$target"
    ok "unlink $target"
  elif [[ -L $target || -e $target ]]; then
    warn "not removing $target (it no longer points at the managed payload)"
  fi
}

restore_backup() {
  local backup=$1 target=$2
  if [[ -n $backup && -e $backup ]]; then
    run mkdir -p -- "$(dirname -- "$target")"
    run cp -a -- "$backup" "$target"
    ok "restored $target"
  fi
}

remove_copy() {
  local target=$1 backup=$2 expected=$3
  local actual

  if [[ ! -e $target ]]; then
    return 0
  fi

  if [[ -n $expected ]]; then
    actual=$(sha256sum -- "$target" | awk '{print $1}')
    if [[ $actual != "$expected" ]]; then
      warn "not removing $target (modified since install)"
      return 0
    fi
  fi

  if [[ -n $backup && -e $backup ]]; then
    restore_backup "$backup" "$target"
  else
    run rm -- "$target"
    ok "remove $target"
  fi
}
