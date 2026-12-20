MODULE_NAME=mise
MODULE_ORDER=25
MODULE_DESC="mise for Node/Python/pnpm and other per-project toolchains"
MODULE_DEFAULT=1
MODULE_REQUIRES=(curl)
MODULE_PACKAGES_ARCH=(curl)
MODULE_PACKAGES_DEBIAN=(curl)
MODULE_PACKAGES_FEDORA=(curl)
MODULE_OMARCHY=safe

module_install_deps() {
  if have mise; then
    return 0
  fi

  # A platform installer (for example brazo's toolchain profile) may preinstall
  # mise before this module runs in the optional post-install step. This module
  # remains the canonical installer for standalone use; when the binary already
  # exists it only records that expectation.
  info "mise is not installed"
  if (( DRY_RUN )); then
    printf '  would install mise to ~/.local/bin with https://mise.run\n'
    return 0
  fi

  if ! { (( INSTALL_DEPS )) || confirm "Install mise to ~/.local/bin?" yes; }; then
    die "mise is required for this module"
  fi

  run mkdir -p -- "$HOME/.local/bin"
  run_shell 'curl -fsSL https://mise.run | sh'
  have mise || die "mise installation did not produce a mise binary"
}

module_apply() {
  if (( DRY_RUN )); then
    printf '  would verify mise and leave tool selection to the user\n'
    return 0
  fi

  if ! have mise; then
    error "mise is not on PATH"
    return 1
  fi

  local mise_bin
  mise_bin=$(type -P mise)
  if [[ -z $mise_bin ]]; then
    error "mise is not an executable on PATH"
    return 1
  fi

  # A platform installer may provide mise outside ~/.local/bin. Record the
  # binary that is actually used, and drop the old ~/.local/bin entry from
  # earlier module versions so `status` stays clean.
  if [[ $mise_bin != "$HOME/.local/bin/mise" ]]; then
    manifest_remove_entry mise meta "$HOME/.local/bin/mise"
  fi

  # The zsh layer activates mise in conf.d/70-tools.zsh. This module only owns
  # the binary and records that the integration is expected.
  manifest_record mise meta "https://mise.run" "$mise_bin" "" ""
  ok "mise $(mise --version 2>/dev/null | head -1) ($mise_bin)"
  printf '  Global tools: mise use -g node@lts; mise use -g python@3.13\n'
}
