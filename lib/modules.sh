#!/usr/bin/env bash
# shellcheck shell=bash
#
# Module discovery, selection, dependency checks and generic removal.

MODULES_DIR="${MODULES_DIR:-$ROOT_DIR/modules}"

module_path() {
  printf '%s/%s.sh' "$MODULES_DIR" "$1"
}

module_exists() {
  [[ -f $(module_path "$1") ]]
}

module_names() {
  find "$MODULES_DIR" -maxdepth 1 -type f -name '*.sh' -printf '%f\n' |
    sed 's/\.sh$//' | sort
}

module_load() {
  local name=$1
  [[ -f $(module_path "$name") ]] || die "unknown module: $name"

  MODULE_NAME=""
  MODULE_DESC=""
  MODULE_DEFAULT=0
  MODULE_ORDER=50
  MODULE_REQUIRES=()
  MODULE_PACKAGES_ARCH=()
  MODULE_PACKAGES_DEBIAN=()
  MODULE_PACKAGES_FEDORA=()
  MODULE_OS=()
  MODULE_OMARCHY=""
  MODULE_PROOT=""
  MODULE_TERMUX=""
  MODULE_BRAZO_NATIVE=""
  unset -f module_apply module_remove module_status module_install_deps module_check 2>/dev/null || true

  # shellcheck disable=SC1090
  source "$(module_path "$name")"
  [[ ${MODULE_NAME:-} == "$name" ]] || die "module $name did not set MODULE_NAME=$name"
}

module_supported() {
  local os

  if (( IS_OMARCHY )) && [[ ${MODULE_OMARCHY:-} == skip ]]; then
    warn "module $MODULE_NAME is not used on Omarchy"
    return 1
  fi

  if (( ! IS_OMARCHY )) && [[ ${MODULE_OMARCHY:-} == only ]]; then
    warn "module $MODULE_NAME is Omarchy-only"
    return 1
  fi

  if (( IS_PROOT )) && [[ ${MODULE_PROOT:-} == skip ]]; then
    warn "module $MODULE_NAME is not usable inside a proot guest"
    return 1
  fi

  if (( IS_TERMUX )) && [[ ${MODULE_TERMUX:-} == skip ]]; then
    warn "module $MODULE_NAME is not usable in Termux"
    return 1
  fi

  if (( IS_BRAZO_NATIVE )) && [[ ${MODULE_BRAZO_NATIVE:-} == skip ]]; then
    warn "module $MODULE_NAME is not usable in Brazo Native"
    return 1
  fi

  if (( ${#MODULE_OS[@]} )); then
    for os in "${MODULE_OS[@]}"; do
      [[ $os == "$OS_FAMILY" ]] && return 0
    done
    warn "module $MODULE_NAME does not support $OS_FAMILY"
    return 1
  fi

  return 0
}

module_missing_commands() {
  local cmd
  for cmd in "${MODULE_REQUIRES[@]:-}"; do
    [[ -n $cmd ]] || continue
    have "$cmd" || printf '%s\n' "$cmd"
  done
}

module_missing_packages() {
  case $OS_FAMILY in
    arch) printf '%s\n' "${MODULE_PACKAGES_ARCH[@]:-}" ;;
    debian) printf '%s\n' "${MODULE_PACKAGES_DEBIAN[@]:-}" ;;
    fedora) printf '%s\n' "${MODULE_PACKAGES_FEDORA[@]:-}" ;;
  esac
}

ensure_requirements() {
  local missing_cmd missing_pkg
  local -a missing_cmds=() missing_pkgs=()

  mapfile -t missing_cmds < <(module_missing_commands | sed '/^$/d')
  if (( ${#missing_cmds[@]} == 0 )); then
    return 0
  fi

  mapfile -t missing_pkgs < <(module_missing_packages | sed '/^$/d')

  info "Module $MODULE_NAME is missing: ${missing_cmds[*]}"
  if (( ${#missing_pkgs[@]} > 0 )); then
    info "Packages for $OS_FAMILY: ${missing_pkgs[*]}"
  else
    warn "No package mapping for $OS_FAMILY; install the commands manually."
  fi

  if (( DRY_RUN )); then
    warn "dry run: dependencies were not installed"
    return 0
  fi

  if (( DOTFILES_SKIP_DEPS )); then
    die "missing required commands: ${missing_cmds[*]} (DOTFILES_SKIP_DEPS=1; install them first)"
  fi

  if (( DOTFILES_NO_SUDO )) && (( ${#missing_pkgs[@]} > 0 )); then
    die "missing packages: ${missing_pkgs[*]} (DOTFILES_NO_SUDO=1; install them as root first)"
  fi

  if (( ${#missing_pkgs[@]} > 0 )) && { (( INSTALL_DEPS )) || confirm "Install these packages now?" yes; }; then
    pkg_install "${missing_pkgs[@]}" || die "package installation failed"
  else
    die "missing required commands: ${missing_cmds[*]}"
  fi

  mapfile -t missing_cmds < <(module_missing_commands | sed '/^$/d')
  if (( ${#missing_cmds[@]} > 0 )); then
    die "still missing required commands: ${missing_cmds[*]}"
  fi
}

apply_module() {
  local name=$1

  module_load "$name"
  module_supported || return 0
  ensure_requirements
  if declare -F module_install_deps >/dev/null; then
    module_install_deps
  fi
  module_apply
}

remove_module() {
  local name=$1
  local ts module strategy source target backup extra

  module_load "$name"

  if declare -F module_remove >/dev/null; then
    module_remove
    manifest_remove_entries_for "$name"
    return 0
  fi

  while IFS=$'\t' read -r ts module strategy source target backup extra; do
    [[ -n ${module:-} ]] || continue
    case $strategy in
      link) unlink_managed "$target" "$source" ;;
      append) remove_block "$target" "$module" "$extra" ;;
      line) remove_line "$target" "$extra" ;;
      meta) : ;;
      copy) remove_copy "$target" "$backup" "$extra" ;;
      system)
        if (( ALLOW_SYSTEM )); then
          restore_backup "$backup" "$target"
        else
          warn "not restoring $target without --allow-system"
        fi
        ;;
      *) warn "unknown manifest strategy: $strategy" ;;
    esac
  done < <(manifest_entries_for "$name")

  manifest_remove_entries_for "$name"
}

print_module_list() {
  local name loaded default desc status
  printf '%-18s %-8s %s\n' "MODULE" "DEFAULT" "DESCRIPTION"

  while IFS= read -r name; do
    module_load "$name"
    default=${MODULE_DEFAULT:-0}
    if (( default )); then default=yes; else default=no; fi
    if manifest_has_module "$name"; then status="applied"; else status=""; fi
    printf '%-18s %-8s %s %s\n' "$name" "$default" "${MODULE_DESC:-}" "$status"
  done < <(module_names)
}

status_modules() {
  local name state ts module strategy source target backup extra
  printf '%-18s %-12s %s\n' "MODULE" "STATE" "TARGETS"
  while IFS= read -r name; do
    state="not applied"
    if manifest_has_module "$name"; then
      state="applied"
      while IFS=$'\t' read -r ts module strategy source target backup extra; do
        [[ -n ${target:-} ]] || continue
        if [[ ! -e $target && ! -L $target ]]; then
          state="incomplete"
        elif [[ $strategy == link ]] && ! _symlink_matches "$target" "$source"; then
          state="modified"
        fi
      done < <(manifest_entries_for "$name")
      printf '%-18s %-12s %s\n' "$name" "$state" "$(manifest_targets_for "$name" | tr '\n' ' ')"
    else
      printf '%-18s %-12s %s\n' "$name" "$state" ""
    fi
  done < <(module_names)
}

select_modules_interactive() {
  local -a names=()
  local name

  while IFS= read -r name; do
    names+=("$name")
  done < <(module_names)

  if have gum; then
    gum choose --no-limit --header "Select modules to apply" "${names[@]}"
    return
  fi

  info "Available modules: ${names[*]}"
  ask "Modules (space-separated)" "" | tr ' ' '\n' | sed '/^$/d'
}

resolve_modules() {
  local -a requested=("$@")
  local name

  if (( ${#requested[@]} == 0 )); then
    if (( YES )) || [[ ! -t 0 ]]; then
      while IFS= read -r name; do
        module_load "$name"
        if (( ${MODULE_DEFAULT:-0} )); then
          printf '%s\t%s\n' "${MODULE_ORDER:-50}" "$name"
        fi
      done < <(module_names) | sort -n -k1,1 -k2,2 | cut -f2
      return
    fi
    select_modules_interactive
    return
  fi

  printf '%s\n' "${requested[@]}"
}

apply_selected() {
  local -a modules=("$@")
  local name failures=0

  (( ${#modules[@]} )) || die "no modules selected"

  for name in "${modules[@]}"; do
    info "Applying $name"
    if ! apply_module "$name"; then
      error "module $name failed"
      ((failures++))
    fi
  done

  if (( failures > 0 )); then
    error "$failures module(s) failed"
    return 1
  fi
  ok "done"
}

remove_selected() {
  local -a modules=("$@")
  local name
  (( ${#modules[@]} )) || die "no modules selected"

  for name in "${modules[@]}"; do
    info "Removing $name"
    remove_module "$name"
  done
}
