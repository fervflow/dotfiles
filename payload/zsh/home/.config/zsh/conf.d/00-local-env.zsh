# Early local settings, sourced before options, completion and prompt.
# Create this file in ~/.config/zsh/local.env (it is intentionally untracked).
#
# Examples:
#   DOTFILES_PROMPT=starship
#   DOTFILES_OMARCHY_SHARED=1
#   export SOME_TOOL_HOME="$HOME/.some-tool"

if [[ -r $DOTFILES_ZSH_DIR/local.env ]]; then
  source "$DOTFILES_ZSH_DIR/local.env"
fi
