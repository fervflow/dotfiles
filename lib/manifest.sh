#!/usr/bin/env bash
# shellcheck shell=bash
#
# Manifest handling.
#
# One tab-separated row per managed target:
#   timestamp  module  strategy  source  target  backup  extra
#
# `source` and `target` are absolute paths. `extra` holds the marker for
# append entries or the checksum for copy entries.

manifest_init() {
  state_init
  [[ -f $MANIFEST_FILE ]] || : > "$MANIFEST_FILE"
}

manifest_record() {
  local module=$1 strategy=$2 source=$3 target=$4 backup=${5:-} extra=${6:-}
  (( DRY_RUN )) && return 0
  manifest_init

  # An identical entry is already applied; re-running the installer should not
  # churn the manifest.
  if [[ $strategy == append || $strategy == line || $strategy == link || $strategy == meta ]]; then
    # These operations can be re-run without a new backup. Keep the original
    # backup path; an unchanged re-apply should not churn the manifest.
    if awk -F'\t' -v m="$module" -v s="$strategy" -v src="$source" -v t="$target" -v e="${extra:--}" \
         '$2 == m && $3 == s && $4 == src && $5 == t && $7 == e { found = 1 }
          END { exit !found }' "$MANIFEST_FILE"; then
      return 0
    fi
  else
    if awk -F'\t' -v m="$module" -v s="$strategy" -v src="$source" -v t="$target" \
         -v b="${backup:--}" -v e="${extra:--}" \
         '$2 == m && $3 == s && $4 == src && $5 == t && $6 == b && $7 == e { found = 1 }
          END { exit !found }' "$MANIFEST_FILE"; then
      return 0
    fi
  fi

  # Keep one entry per module/strategy/target. Re-applying a module should not
  # grow the manifest indefinitely.
  local tmp
  tmp=$(mktemp)
  awk -F'\t' -v m="$module" -v s="$strategy" -v t="$target" \
    '!($2 == m && $3 == s && $5 == t)' "$MANIFEST_FILE" > "$tmp"
  mv -- "$tmp" "$MANIFEST_FILE"

  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
    "$(date +%s)" "$module" "$strategy" "$source" "$target" "${backup:--}" "${extra:--}" \
    >> "$MANIFEST_FILE"
}

manifest_entries_for() {
  local module=$1
  [[ -r $MANIFEST_FILE ]] || return 0
  awk -F'\t' -v m="$module" '$2 == m { print }' "$MANIFEST_FILE"
}

manifest_remove_entry() {
  local module=$1 strategy=$2 target=$3 tmp
  (( DRY_RUN )) && return 0
  [[ -r $MANIFEST_FILE ]] || return 0

  tmp=$(mktemp)
  awk -F'\t' -v m="$module" -v s="$strategy" -v t="$target" \
    '!($2 == m && $3 == s && $5 == t)' "$MANIFEST_FILE" > "$tmp"
  mv -- "$tmp" "$MANIFEST_FILE"
}

manifest_remove_entries_for() {
  local module=$1 tmp
  [[ -r $MANIFEST_FILE ]] || return 0
  (( DRY_RUN )) && return 0

  tmp=$(mktemp)
  awk -F'\t' -v m="$module" '$2 != m { print }' "$MANIFEST_FILE" > "$tmp"
  mv -- "$tmp" "$MANIFEST_FILE"
}

manifest_targets_for() {
  local module=$1
  manifest_entries_for "$module" | cut -f5
}

manifest_has_module() {
  local module=$1
  [[ -r $MANIFEST_FILE ]] && awk -F'\t' -v m="$module" '$2 == m { found = 1 } END { exit !found }' "$MANIFEST_FILE"
}
