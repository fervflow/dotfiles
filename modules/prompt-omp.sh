MODULE_NAME=prompt-omp
MODULE_ORDER=30
MODULE_DESC="Oh My Posh binary and the personal prompt theme"
if (( ${IS_BRAZO_NATIVE:-0} )); then
  MODULE_DEFAULT=0
else
  MODULE_DEFAULT=1
fi
MODULE_REQUIRES=(curl)
MODULE_PACKAGES_ARCH=(curl)
MODULE_PACKAGES_DEBIAN=(curl)
MODULE_PACKAGES_FEDORA=(curl)
MODULE_OMARCHY=safe

OMP_VERSION=${OMP_VERSION:-33.4.2}

_omp_asset() {
  case $(uname -m) in
    x86_64|amd64) printf 'posh-linux-amd64\n' ;;
    aarch64|arm64) printf 'posh-linux-arm64\n' ;;
    armv7l|armv6l) printf 'posh-linux-arm\n' ;;
    *) return 1 ;;
  esac
}

_install_omp_binary() {
  local asset base tmp expected actual
  asset=$(_omp_asset) || {
    error "no Oh My Posh binary for architecture $(uname -m)"
    return 1
  }

  base="https://github.com/JanDeDobbeleer/oh-my-posh/releases/download/v${OMP_VERSION}"
  tmp=$(mktemp -d)

  info "Downloading Oh My Posh ${OMP_VERSION} (${asset})"
  run curl -fsSL -o "$tmp/$asset" "$base/$asset" || return 1
  run curl -fsSL -o "$tmp/checksums.txt" "$base/checksums.txt" || return 1

  if (( ! DRY_RUN )); then
    expected=$(awk -v asset="$asset" '$2 == asset { print $1 }' "$tmp/checksums.txt")
    actual=$(sha256sum -- "$tmp/$asset" | awk '{ print $1 }')
    if [[ -z $expected || $expected != "$actual" ]]; then
      rm -rf -- "$tmp"
      error "checksum verification failed for $asset"
      return 1
    fi
  fi

  run mkdir -p -- "$HOME/.local/bin"
  run install -m 0755 -- "$tmp/$asset" "$HOME/.local/bin/oh-my-posh" || return 1
  rm -rf -- "$tmp"
}

module_install_deps() {
  if have oh-my-posh; then
    return 0
  fi

  info "Oh My Posh is not installed"
  if (( DRY_RUN )); then
    printf '  would try the AUR package oh-my-posh-bin, then the pinned release binary\n'
    return 0
  fi

  if (( ! IS_PROOT )) && (( ! DOTFILES_NO_SUDO )) && (( IS_OMARCHY )) && have omarchy && omarchy pkg aur accessible >/dev/null 2>&1; then
    if (( INSTALL_DEPS )) || confirm "Install oh-my-posh-bin from the AUR?" yes; then
      if pkg_install_aur oh-my-posh-bin && have oh-my-posh; then
        ok "installed oh-my-posh from the AUR"
        return 0
      fi
      warn "AUR install did not produce oh-my-posh; falling back to the release binary"
    fi
  fi

  if (( INSTALL_DEPS )) || confirm "Download the pinned Oh My Posh binary to ~/.local/bin?" yes; then
    _install_omp_binary
    have oh-my-posh || die "Oh My Posh installation failed"
    return 0
  fi

  die "Oh My Posh is required for the prompt-omp module"
}

module_apply() {
  local theme=$HOME/.config/ohmyposh/ferv-theme.toml
  local source="$ROOT_DIR/payload/zsh/home/.config/ohmyposh/ferv-theme.toml"

  if [[ ! -r $theme && ! -r $source ]]; then
    warn "the OMP theme is not installed; select the zsh module too"
  fi

  # The theme file itself is linked by the zsh module; record this module as
  # applied without owning a second copy of the same target.
  manifest_record prompt-omp meta "$source" "$theme" "" ""
  set_prompt_selection ohmyposh || return 1
  ok "prompt-omp is ready"
}
