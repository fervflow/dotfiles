# dotfiles

Layered, opt-in user configuration for Omarchy, Arch/CachyOS, Fedora, Debian,
generic proot guests and Brazo Native (native Ubuntu arm64 guest).

The rule is simple: **the platform owns its layer; this repository owns only
the delta.** Bash stays the login shell. zsh is the interactive shell. GNU Stow
is not used.

On Omarchy the platform is Omarchy. On an Android tablet, the original brazo
installer provisions Termux, proot, X11 and the desktop; Brazo Native runs a
native Ubuntu 26.04 arm64 guest without proot. This repository supplies only the
portable user layer for both. They treat dotfiles as an optional post-install
step (off by default), never as a core phase. The contract used by the original
brazo tablet installer lives at:

<https://github.com/fervflow/brazo/blob/main/docs/dotfiles-contract.md>.

## Quick start

```sh
# SSH
git clone git@github.com:fervflow/dotfiles.git ~/dotfiles
# or HTTPS
git clone https://github.com/fervflow/dotfiles.git ~/dotfiles

cd ~/dotfiles

./dotfiles list
./dotfiles plan zsh bash-bridge prompt-omp mise terminal-kitty git
./dotfiles apply zsh bash-bridge prompt-omp mise terminal-kitty git
```

`./dotfiles` is a thin wrapper around `bin/dotfiles`, so all commands can be run
from the repository root.

`apply` reports missing commands/packages for your distro and asks before
installing them. `--install-deps` skips that question.

Open a new terminal afterwards. If the bridge misbehaves:

```sh
DOTFILES_NO_ZSH=1
./dotfiles remove bash-bridge
```

## Commands

```text
./dotfiles list
./dotfiles status
./dotfiles plan [modules...]
./dotfiles apply [modules...]
./dotfiles remove [modules...]
./dotfiles prompt [status|starship|ohmyposh|none]
./dotfiles repair
./dotfiles doctor
./dotfiles bench
./dotfiles backup
./dotfiles menu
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
| `prompt-omp` | yes (no on Brazo Native) | Oh My Posh binary and personal theme; selects OMP |
| `prompt-starship` | no (yes on Brazo Native) | Starship with an OMP-like theme; selects Starship |
| `mise` | yes | canonical mise binary for Node/Python/pnpm; the zsh layer activates it |
| `terminal-kitty` | yes | Kitty typography/behavior after the platform theme include |
| `terminal-alacritty` | no | Alacritty personal config; imports the platform `theme.toml` when present |
| `git` | yes | personal Git settings through an XDG include |
| `keyd` | no | keyd mapping; `KEYD_PROFILE=alt` selects the second profile; skipped under proot/Termux |

## How to change values

The repository is the source of truth. Most live files are symlinks into
`payload/`, so editing either side edits the same file.

1. **Tracked values** — edit the file under `payload/`.
   - Kitty fonts/cursor: `payload/terminal-kitty/home/.config/kitty/fer.conf`
   - zsh aliases: `payload/zsh/home/.config/zsh/conf.d/50-aliases.zsh`
   - prompt theme: `payload/zsh/home/.config/ohmyposh/ferv-theme.toml`
   - new file: add it under the module's `payload/.../home/` tree, then run
     `./dotfiles apply <module>` so the new symlink is created.

2. **Managed append blocks** — `.bashrc`, `kitty.conf` and the Git config get
   marked `dotfiles:<module>:<name>` blocks. Change the module or its payload
   and re-apply the module; do not delete the markers manually.

3. **Machine-only values** — use the untracked files:
   - `~/.config/zsh/local.env` — early settings, e.g. `DOTFILES_PROMPT=starship`
   - `~/.config/zsh/local.zsh` — late aliases/functions/PATH additions
   - `~/.config/zsh/local.zsh` has the final word.

4. **After editing**:

   ```sh
   ./dotfiles plan <module>
   ./dotfiles apply <module>
   ./dotfiles status
   ```

   For zsh-only changes, `exec zsh` is enough. Kitty auto-reloads its config.

Prompt selection can also be changed without editing files:

```sh
./dotfiles prompt starship
./dotfiles prompt ohmyposh
./dotfiles prompt status
exec zsh
```

Applying `prompt-starship` selects Starship; applying `prompt-omp` selects Oh My
Posh. The manual equivalent is `DOTFILES_PROMPT=starship` in
`~/.config/zsh/local.env`.

Modules that need explicit action:

```sh
# keyd: current mapping is the default profile
./dotfiles apply keyd --allow-system

# keyd: second keyboard mapping
KEYD_PROFILE=alt ./dotfiles apply keyd --allow-system

# Alacritty: existing alacritty.toml is a deliberate conflict
./dotfiles apply terminal-alacritty --force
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
- `omarchy-reinstall-configs` is destructive; run `./dotfiles repair`
  afterwards.
- Do not edit `/usr/share/omarchy`; it belongs to the package.
- The vendored `_omarchy` completion is MIT, from `omarchy-zsh 1.5.0`.

## proot guests

The same modules run inside a proot Linux guest, including Termux + proot on
Android. The platform installer owns Termux, X11, the GPU policy and the base
packages; this repository owns only the user layer. Two environment variables
make `apply` safe there:

```sh
DOTFILES_SKIP_DEPS=1 DOTFILES_NO_SUDO=1 \
  ./dotfiles --yes apply zsh bash-bridge prompt-omp mise terminal-kitty git
```

- `DOTFILES_SKIP_DEPS=1` never runs a package manager. If a required command is
  missing, the module fails with a clear message instead of trying `sudo`.
- `DOTFILES_NO_SUDO=1` suppresses `sudo` for the modules that still need a
  system change. `keyd` is skipped under proot/Termux because it needs real
  input devices and systemd.
- The platform installer must preinstall the base commands: `zsh`, `git`,
  `fzf`, `kitty`, `curl`, `eza` and `zoxide`. brazo’s `toolchain` profile
  installs `mise`; when dotfiles runs later as the optional post-install step,
  its `mise` module detects the binary and records its path. On other platforms
  the `mise` module remains the installer, and a normal `./dotfiles apply`
  offers to install the `zsh` module's missing packages (`eza`, `zoxide`, …)
  through the distro package manager.

`mise` is the preferred toolchain manager (Node, Python, pnpm). The zsh layer
activates it in `conf.d/70-tools.zsh`; the `mise` module only ensures the binary
exists. On a proot guest, keep `UV_LINK_MODE=copy` when using uv: proot refuses
hard links.

The exact module list, environment variables and file-ownership rules used by
the Android tablet installer are documented in the brazo contract:

<https://github.com/fervflow/brazo/blob/main/docs/dotfiles-contract.md>.

## Brazo Native

Brazo Native runs the same user layer inside the native Ubuntu 26.04 arm64
guest of the Android app (no proot, no systemd and no root). The platform image
provides `zsh`, `git`, `fzf`, `kitty`, `curl`, `starship`, `mise`, `eza` and
`zoxide` (`/usr/local/bin` for the standalone binaries). Its `brazo-dotfiles`
helper clones this repository into `~/dotfiles` and runs the installer directly
from the guest shell:

```sh
DOTFILES_SKIP_DEPS=1 DOTFILES_NO_SUDO=1 UV_LINK_MODE=copy \
  ./dotfiles --yes apply zsh bash-bridge prompt-starship mise terminal-kitty git
```

- Brazo Native is detected from `BRAZO_ROOT` plus `/etc/brazo/brazo-env.sh`.
  `prompt-starship` is then the default prompt module and `prompt-omp` is not;
  the zsh prompt also defaults to Starship while `DOTFILES_PROMPT` is unset.
- `keyd` is skipped: it needs systemd and real input devices.
- The `mise` module records the binary found on `PATH` (for example
  `/usr/local/bin/mise`) instead of assuming `~/.local/bin/mise`, so
  `./dotfiles status` is clean when the platform provides it.
- Scripts and compiled programs in `$HOME` execute directly from the guest
  shell. The runtime hook starts them through the image loader instead of
  asking Android to execute files in app storage; use `./dotfiles`, not
  `bash ./dotfiles`.
- The platform owns the Kitty palette include; `terminal-kitty` only adds the
  personal fragment after it.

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
