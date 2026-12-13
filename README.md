# dotfiles

Layered, opt-in dotfiles for Omarchy, Arch/CachyOS, Fedora and Debian — including the
proot/Android guest used by the `slate` tablet installer.

The rule is simple: **Omarchy owns its layer; this repository owns only the
delta.** Bash stays the login shell. zsh is the interactive shell. GNU Stow is
not used.

## Quick start

```sh
git clone git@github.com:fervflow/dotfiles.git
cd dotfiles

./bin/dotfiles list
./bin/dotfiles plan zsh bash-bridge prompt-omp mise terminal-kitty git
./bin/dotfiles apply zsh bash-bridge prompt-omp mise terminal-kitty git
```

`apply` reports missing commands/packages for your distro and asks before
installing them. `--install-deps` skips that question.

Open a new terminal afterwards. If the bridge misbehaves:

```sh
DOTFILES_NO_ZSH=1
./bin/dotfiles remove bash-bridge
```

## Commands

```text
./bin/dotfiles list
./bin/dotfiles status
./bin/dotfiles plan [modules...]
./bin/dotfiles apply [modules...]
./bin/dotfiles remove [modules...]
./bin/dotfiles prompt [status|starship|ohmyposh|none]
./bin/dotfiles repair
./bin/dotfiles doctor
./bin/dotfiles bench
./bin/dotfiles backup
./bin/dotfiles menu
```

Useful options:

```text
-n, --dry-run        print actions without changing anything
-y, --yes            answer yes to confirmation prompts
    --force          back up and replace conflicting targets
    --install-deps   install missing required packages without asking
    --allow-system   allow system modules (keyd)
    --exclude NAME   exclude a module
    --no-color       disable colors
    --verbose        print commands
```

`plan` is always a dry run. `apply` with no modules opens a picker (`gum`), or
applies defaults with `--yes`.

## Modules

| Module | Default | Purpose |
|---|---|---|
| `zsh` | yes | zsh entrypoint, layered config, Antidote, F-Sy-H, fzf-tab |
| `bash-bridge` | yes | launch zsh from interactive bash without `chsh` |
| `prompt-omp` | yes | Oh My Posh binary and personal theme; selects OMP |
| `prompt-starship` | no | optional Starship with an OMP-like theme; selects Starship |
| `mise` | yes | mise binary for Node/Python/pnpm; the zsh layer activates it |
| `terminal-kitty` | yes | Kitty settings after Omarchy's theme include |
| `terminal-alacritty` | no | Alacritty config with theme/personal imports |
| `git` | yes | personal Git settings through an XDG include |
| `keyd` | no | keyd mapping; `KEYD_PROFILE=alt` selects the second profile; skipped under proot/Termux |

The old Alacritty KDE/portal theme-sync scripts and the Apple keyboard script
remain legacy, explicit files. They are not applied by default.

## How to change values

The repository is the source of truth. Most live files are symlinks into
`payload/`, so editing either side edits the same file.

1. **Tracked values** — edit the file under `payload/`.
   - Kitty fonts/cursor: `payload/terminal-kitty/home/.config/kitty/fer.conf`
   - zsh aliases: `payload/zsh/home/.config/zsh/conf.d/50-aliases.zsh`
   - prompt theme: `payload/zsh/home/.config/ohmyposh/ferv-theme.toml`
   - new file: add it under the module's `payload/.../home/` tree, then run
     `./bin/dotfiles apply <module>` so the new symlink is created.

2. **Managed append blocks** — `.bashrc`, `kitty.conf` and the Git config get
   marked `dotfiles:<module>:<name>` blocks. Change the module or its payload
   and re-apply the module; do not delete the markers manually.

3. **Machine-only values** — use the untracked files:
   - `~/.config/zsh/local.env` — early settings, e.g. `DOTFILES_PROMPT=starship`
   - `~/.config/zsh/local.zsh` — late aliases/functions/PATH additions
   - `~/.config/zsh/local.zsh` has the final word.

4. **After editing**:

   ```sh
   ./bin/dotfiles plan <module>
   ./bin/dotfiles apply <module>
   ./bin/dotfiles status
   ```

   For zsh-only changes, `exec zsh` is enough. Kitty auto-reloads its config.

Prompt selection can also be changed without editing files:

```sh
./bin/dotfiles prompt starship
./bin/dotfiles prompt ohmyposh
./bin/dotfiles prompt status
exec zsh
```

Applying `prompt-starship` selects Starship; applying `prompt-omp` selects Oh My
Posh. The manual equivalent is `DOTFILES_PROMPT=starship` in
`~/.config/zsh/local.env`.

Modules that need explicit action:

```sh
# keyd: current mapping is the default profile
./bin/dotfiles apply keyd --allow-system

# keyd: second keyboard mapping
KEYD_PROFILE=alt ./bin/dotfiles apply keyd --allow-system

# Alacritty: existing alacritty.toml is a deliberate conflict
./bin/dotfiles apply terminal-alacritty --force
```

## Safety and idempotency

- Every target is recorded in `~/.local/state/dotfiles/manifest.tsv`.
- Re-running `apply` is idempotent: links, append blocks and the manifest are
  not duplicated, and no backup is created unless a target needs one.
- Existing non-managed files are never adopted; use `--force` to back them up.
- `remove` only removes recorded entries and never deletes modified files.
- Backups: `~/.local/state/dotfiles/backups/<timestamp>/`.
- System modules require `--allow-system`.

## Omarchy

- Keep bash as the login shell. Do not use `chsh`.
- `omarchy update` is used for updates on Omarchy.
- `omarchy-reinstall-configs` is destructive; run `./bin/dotfiles repair`
  afterwards.
- Do not edit `/usr/share/omarchy`; it belongs to the package.
- The vendored `_omarchy` completion is MIT, from `omarchy-zsh 1.5.0`.

## Android, Termux and proot

The same modules run inside a Termux + proot Linux guest (for example the
`slate` installer’s Debian or Arch guest). Two environment variables make the
installer safe there:

```sh
DOTFILES_SKIP_DEPS=1 DOTFILES_NO_SUDO=1 \
  ./bin/dotfiles --yes apply zsh bash-bridge prompt-omp mise terminal-kitty git
```

- `DOTFILES_SKIP_DEPS=1` never runs a package manager. If a required command is
  missing, the module fails with a clear message instead of trying `sudo`.
- `DOTFILES_NO_SUDO=1` suppresses `sudo` for the modules that still need a
  system change. `keyd` is skipped under proot/Termux because it needs real
  input devices and systemd.
- Install the base packages first (the `slate` installer does this): `zsh`,
  `git`, `fzf`, `kitty`, `curl`, `mise` or the mise installer.

`mise` is the preferred toolchain manager (Node, Python, pnpm). The zsh layer
activates it in `conf.d/70-tools.zsh`; the `mise` module only ensures the binary
exists. On the tablet, keep `UV_LINK_MODE=copy` when using uv: proot refuses
hard links.

## History

History is not managed by the installer. The new config keeps using
`~/.zsh_history`. To import old bash history once:

```sh
cp ~/.zsh_history ~/.zsh_history.bak
cat ~/.bash_history ~/.zsh_history.bak > ~/.zsh_history
exec zsh
```

Check it with `fc -l 1 5` or `Ctrl+R`.

## Troubleshooting

If zsh prints `command not found: _complete`, `_ignored` or `_setup` on Tab,
remove the stale completion cache:

```sh
rm -f ~/.cache/zsh/zcompdump-*
exec zsh
```

The current config avoids the old `compinit -C` path that caused this.

## Tests

```sh
./tests/run.sh
```

Tests use a temporary `HOME` and do not touch the real configuration.
