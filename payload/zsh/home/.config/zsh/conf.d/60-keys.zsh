# Key bindings.
#
# Kitty uses kitty_mod = ctrl+shift, so Ctrl+Shift+Left/Right may switch tabs
# before zsh sees them. The bindings below cover the sequences that do reach
# zsh in Kitty and Alacritty; unused sequences are harmless.

bindkey -e

# Backspace and Ctrl+Backspace.
bindkey '^H' backward-kill-word
bindkey '^?' backward-delete-char

# Prefix-aware history search.
bindkey '^[[A' history-search-backward
bindkey '^[[B' history-search-forward

# Word movement. Ctrl+Left/Right is the reliable pair in Kitty.
bindkey '^[[1;5D' backward-word
bindkey '^[[1;5C' forward-word
bindkey '^[[1;6D' backward-word
bindkey '^[[1;6C' forward-word

# Home / End and Shift+Home / Shift+End.
bindkey '^[[H' beginning-of-line
bindkey '^[[F' end-of-line
bindkey '^[[1;2H' beginning-of-line
bindkey '^[[1;2F' end-of-line

# Delete and paging.
bindkey '^[[3~' delete-char
bindkey '^[[5~' up-line-or-history
bindkey '^[[6~' down-line-or-history

# Completion menu cycling.
bindkey '^[[Z' reverse-menu-complete
if bindkey -l 2>/dev/null | grep -qx menuselect; then
  bindkey -M menuselect '^[[Z' reverse-menu-complete
fi
