# dotfiles

A layered, opt-in dotfiles setup for Omarchy, Arch/CachyOS, Fedora and Debian.

The important rule:

> **Omarchy owns its layer. This repository owns only the delta.**

The login shell stays **bash** on Omarchy. zsh is the interactive shell, started
from the terminal or from the `bash-bridge` module. `chsh` is deliberately not
used.

GNU Stow is no longer used. Stow assumes it owns the target tree, and Omarchy's
home directory is full of real files that it does not own. This installer uses
per-file links, append blocks, a manifest and backups instead.

## Quick start

```sh
git clone git@github.com:fervflow/dotfiles.git
cd dotfiles

./bin/dotfiles list
./bin/dotfiles plan zsh bash-bridge prompt-omp terminal-kitty git
./bin/dotfiles apply zsh bash-bridge prompt-omp terminal-kitty git
```

`apply` checks the selected modules' requirements, shows the missing packages
for your distro, and asks before installing them. Use `--install-deps` to skip
that question. The `zsh` module needs `zsh`, `git` and `fzf`; `prompt-omp`
needs `curl`. On Omarchy these are normally already present.

The first zsh start also needs Antidote; the `zsh` module offers to install it
into `~/.local/share/antidote`.

Open a new terminal after applying. If something goes wrong:

```sh
DOTFILES_NO_ZSH=1          # bypass the bash -> zsh bridge for this shell
./bin/dotfiles remove bash-bridge
```

For the Alacritty module, an existing `alacritty.toml` is a deliberate conflict:
review the change and re-run with `--force` to back up and replace it.

For keyd:

```sh
./bin/dotfiles apply keyd --allow-system
KEYD_PROFILE=alt ./bin/dotfiles apply keyd --allow-system
```

The default profile is your current live mapping. The `alt` profile is the
second-keyboard mapping with pause/capslock/right-alt changes.

## Commands

```text
./bin/dotfiles list
./bin/dotfiles status
./bin/dotfiles plan [modules...]
./bin/dotfiles apply [modules...]
./bin/dotfiles remove [modules...]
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
    --allow-system   allow system-level modules (keyd)
    --exclude NAME   exclude a module
    --no-color
    --verbose
```

`plan` is always a dry run. `apply` without module names opens a module picker
(`gum` when installed) or, with `--yes`, applies the default modules.

## What is managed

| Module | Default | Purpose |
|---|---|---|
| `zsh` | yes | zsh entrypoint, layered config, Antidote, F-Sy-H, fzf-tab |
| `bash-bridge` | yes | launch zsh from interactive bash without `chsh` |
| `prompt-omp` | yes | Oh My Posh binary and the personal OMP theme |
| `prompt-starship` | no | optional Starship with an OMP-like theme |
| `terminal-kitty` | yes | personal Kitty fragment layered after Omarchy's theme include |
| `terminal-alacritty` | no | Alacritty config with theme/personal imports |
| `git` | yes | personal Git settings through an XDG include |
| `keyd` | no | system keyd mapping; `KEYD_PROFILE=alt` selects the second profile |

The old Alacritty KDE/portal theme-sync scripts are still present as legacy
files; they are not applied by any default module. The Apple keyboard script
also remains a legacy, explicit system helper.

## Layout

```text
bin/dotfiles                    installer entrypoint
lib/                            core, OS/package helpers, manifest, deploy
modules/                        one small bash file per module
payload/zsh/home/               files linked into $HOME
tests/                          installer tests
```

Inside the zsh payload:

```text
~/.zshrc
~/.zprofile
~/.config/zsh/
  plugins.txt
  starship.toml
  completions/_omarchy          vendored MIT completion, no omarchy-zsh dependency
  conf.d/
    00-local-env.zsh
    01-omarchy.zsh
    05-exports.zsh
    10-options.zsh
    20-completion.zsh
    30-plugins.zsh
    40-prompt.zsh
    50-aliases.zsh
    60-keys.zsh
    70-tools.zsh
    90-local.zsh
  platform/
    arch.zsh
    debian.zsh
    fedora.zsh
    omarchy.zsh
```

## Customization

Machine-specific settings belong in files that are not tracked:

- `~/.config/zsh/local.env` — early settings, sourced before prompt/options.
  Example: `DOTFILES_PROMPT=starship`
- `~/.config/zsh/local.zsh` — late aliases/functions, sourced last.

Do not edit files under `/usr/share/omarchy`: they belong to the package and
are replaced on update.

### Prompt choice

Oh My Posh is the default:

```sh
# usually nothing to do; prompt-omp is a default module
```

Starship is opt-in:

```zsh
# ~/.config/zsh/local.env
DOTFILES_PROMPT=starship
```

Then select `prompt-starship` when applying. The OMP-like Starship theme lives
at `~/.config/zsh/starship.toml`; it is not copied over Omarchy's
`~/.config/starship.toml`.

### Omarchy notes

- Keep bash as the login shell. Do not run `chsh`.
- The `bash-bridge` module appends a marked block to `~/.bashrc`; it is safe to
  remove and re-apply.
- `omarchy update` is used for system updates. Do not use raw pacman as
  `update` on Omarchy.
- `omarchy-reinstall-configs` is destructive: it copies `/etc/skel` over your
  home. Run `./bin/dotfiles repair` afterwards to restore managed links and
  append blocks.
- The repository vendors `_omarchy` completion from `omarchy-zsh 1.5.0` (MIT)
  so Omarchy command completion works without a hard dependency on the package.
  The license is in `payload/zsh/LICENSE.omarchy-zsh`.
- If you want Omarchy's optional shared aliases/functions too, set
  `DOTFILES_OMARCHY_SHARED=1` in `local.env`. This requires `omarchy-zsh` and
  stays off by default.

### Other distributions

The installer detects Arch/CachyOS, Debian/Ubuntu and Fedora. Package
installation is handled by `pacman`, `apt` or `dnf`; Omarchy uses
`omarchy pkg add`. Only the current machine is tested during development; the
other platform fragments are written and guarded but deliberately not exercised
yet.

The shared aliases source a platform fragment at runtime. `update`, `fixpacman`,
`cleanup`, `grubup`, `mirror`, `hw`, `big`, `rip` and `gitpkg` only exist when
the relevant command/distro is available. On Omarchy, `grubup` is removed and
`update` is `omarchy update`.

## Safety model

- Every target is recorded in `~/.local/state/dotfiles/manifest.tsv`.
- Re-running `apply` is idempotent: matching symlinks and append blocks are left
  untouched, the manifest is not duplicated, and no backup directory is created
  unless a target actually needs backing up.
- Existing targets are never adopted. The default is a conflict; `--force`
  backs up the target first.
- `remove` only removes entries recorded for that module and refuses to remove
  a symlink that no longer points at the managed payload.
- `append` blocks are marked and replaced idempotently.
- `plan` and `--dry-run` do not write targets.
- System-level modules require `--allow-system`; `keyd` also reloads the service.
- Backups live in `~/.local/state/dotfiles/backups/<timestamp>/`.

## Troubleshooting

If zsh prints `command not found: _complete`, `_ignored` or `_setup` when you
press Tab, the completion cache was generated with an incomplete `fpath`.
Remove it and open a new shell:

```sh
rm -f ~/.cache/zsh/zcompdump-*
exec zsh
```

The current config avoids the old `compinit -C` cache path that caused this.

## Tests

```sh
./tests/run.sh
```

The tests use a temporary `HOME`, so they do not touch the real configuration.
