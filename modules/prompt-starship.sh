MODULE_NAME=prompt-starship
MODULE_ORDER=40
MODULE_DESC="Starship prompt with a theme close to the personal OMP theme"
if (( ${IS_BRAZO_NATIVE:-0} )); then
  MODULE_DEFAULT=1
else
  MODULE_DEFAULT=0
fi
MODULE_REQUIRES=(starship)
MODULE_PACKAGES_ARCH=(starship)
MODULE_PACKAGES_DEBIAN=(starship)
MODULE_PACKAGES_FEDORA=(starship)
MODULE_OMARCHY=safe

module_apply() {
  manifest_record prompt-starship meta \
    "$ROOT_DIR/payload/zsh/home/.config/zsh/starship.toml" \
    "$HOME/.config/zsh/starship.toml" "" ""
  set_prompt_selection starship || return 1
  ok "Starship is available"
  printf '  Using %s\n' "$HOME/.config/zsh/starship.toml"
}
