# Omarchy overlay.
#
# Omarchy owns the system update path. Do not use raw pacman as `update` here:
# `omarchy update` also runs migrations and handles the Omarchy packages.

if (( $+commands[omarchy] )); then
  update() {
    omarchy update "$@"
  }
fi

# Omarchy uses Limine, not GRUB; keep a stale grub alias out of the way.
unalias grubup 2>/dev/null || true
