# dotfiles (Ubuntu)

My Ubuntu setup: zsh + oh-my-zsh + powerlevel10k, tmux, LazyVim, and a pile of
CLI tools managed by [mise](https://mise.jdx.dev). Configs are symlinked into
`$HOME` with [GNU Stow](https://www.gnu.org/software/stow/).

## New machine

```bash
sudo apt-get install -y git
git clone https://github.com/gfvioli/.dotfiles.git ~/.dotfiles
~/.dotfiles/setup.sh -e "me@example.com" -f "Gian Violi"   # -e/-f optional
```

`setup.sh` is safe to re-run. It:

1. adds the docker / doppler / git apt repos and installs system packages
   (build libs, zsh, stow, docker, podman, ...);
2. stows every package (`stow --adopt */`, then `git checkout` so the repo's
   version wins over Ubuntu's default `.bashrc`/`.profile`);
3. installs oh-my-zsh, powerlevel10k, zsh-autosuggestions, zsh-syntax-highlighting
   and makes zsh the login shell;
4. installs rustup and uv, then mise and **every tool in
   `mise/.config/mise/config.toml`**;
5. installs the tmux plugins (TPM), fzf-git and builds bat's theme cache.

With `-e`/`-f` it writes the git identity to `~/.gitconfig.local` (not tracked).

Afterwards: log out and back in, and make sure the terminal uses a Nerd Font
(wezterm is configured for *MesloLGS Nerd Font Mono*).

## Layout

Each top-level directory is a stow **package**, laid out exactly as it should
appear under `$HOME`:

```
~/.dotfiles/
├── shell/     .profile                 env vars + PATH, shared by bash and zsh
├── zsh/       .zshenv .zshrc .p10k.zsh
├── bash/      .bashrc .bash_logout
├── git/       .config/git/{config,ignore}
├── tmux/      .config/tmux/tmux.conf
├── mise/      .config/mise/config.toml  the tool list
├── nvim/      .config/nvim/             LazyVim
├── wezterm/   .config/wezterm/wezterm.lua
├── starship/  .config/starship.toml     (not active yet, p10k is)
├── bat/ irust/ lazygit/ nushell/ wiki-tui/ yazi/ zellij/
├── setup.sh  README.md  LICENSE         not packages, never linked
└── .stowrc                              --dir=~/.dotfiles --target=~
```

### Stow cheatsheet

Run from `~/.dotfiles` (that's where `.stowrc` is picked up):

```bash
stow */                # link everything
stow -R nvim           # re-link one package (after adding/removing files in it)
stow -D tmux           # unlink one package
stow -n -v zsh         # dry run: show what would happen
stow --adopt zsh       # a real file is in the way: pull it into the repo, then `git diff`
```

Adding a new tool's config, e.g. `~/.config/foo/config.toml`:

```bash
mkdir -p ~/.dotfiles/foo/.config
mv ~/.config/foo ~/.dotfiles/foo/.config/
cd ~/.dotfiles && stow foo
```

> Stow links the **highest directory it can** ("folding"): `~/.config/nvim` is a
> single symlink to `nvim/.config/nvim`. So files a tool writes into its own
> config dir end up in the repo. If a tool writes state there, add it to
> `.gitignore` (see the nushell/lazygit entries), or don't stow that tool.

## Where things live

| What | File |
|---|---|
| Environment variables, `PATH` | `shell/.profile` (bash reads it at login, zsh via `.zshenv`) |
| zsh interactive config, aliases, keybindings | `zsh/.zshrc` |
| CLI tools and versions | `mise/.config/mise/config.toml` |
| Global git ignores | `git/.config/git/ignore` |
| Machine-specific git settings (work email, ...) | `~/.gitconfig.local` (not tracked) |
| tmux plugins | `~/.tmux/plugins` (installed by TPM, not tracked) |
| zsh completion cache | `~/.cache/zsh/` (safe to delete) |

Installers like uv or rustup like to append lines to `.profile`/`.zshrc`; since
those are symlinks into this repo, check `git diff` after installing something.

## Tools (mise)

Everything that isn't a system library comes from mise: neovim, tmux, fzf,
ripgrep, bat, eza, lazygit, yazi, zellij, kubectl, terraform, node, ...

```bash
mise ls                 # what's installed
mise up                 # upgrade everything ("latest" entries)
mise use -g foo         # add a tool (writes to mise/.config/mise/config.toml)
mise install            # install whatever is missing from the config
```

- Most tools are prebuilt release binaries (aqua backend, checksummed).
  `cargo:` entries are crates with no prebuilt release; mise tries
  cargo-binstall first and compiles if there's no binary.
- **neovim** comes from the official release tarballs (`aqua:neovim/neovim`), so
  `latest` = the current stable release, same as building the `stable` tag but
  without compiling. For nightly: `mise use -g aqua:neovim/neovim@nightly`.
- **mprocs** is installed as `cargo:mprocs`: the `mprocs` shortname now installs
  upstream's successor *dekit*, which is a different CLI.
- **rusty-man** is unmaintained and needs `CFLAGS=-std=gnu17` to build with
  GCC 15 (set via `install_env` in the config).
- **fselect** comes from its GitHub release binaries (the crate needs a newer rustc).
- Not in mise: **rust** (rustup), **uv** (official installer, `uv self update`),
  **julia** (juliaup), **go** (`/usr/local/go`).

## zsh

oh-my-zsh with plugins `git zsh-autosuggestions zsh-syntax-highlighting web-search`
and the powerlevel10k theme. p10k's instant prompt is disabled on purpose (it
breaks the transient prompt).

Completions for `rg`, `uv`, `uvx`, `kubectl` and `jj` are generated once and
cached in `~/.cache/zsh`; they regenerate automatically when the binary changes.

### Powerlevel10k

Config is in `zsh/.p10k.zsh`. If you ever re-run `p10k configure`, these were my answers:

- Prompt style: Lean
- Character set: Unicode
- Prompt colors: 256
- Show current time: 24-hour format
- Prompt height: Two lines
- Prompt connection: Dotted
- Prompt frame: Full
- Connection and frame color: Lightest
- Prompt spacing: Compact
- Icons: Many icons
- Prompt flow: Concise
- Enable transient prompt: Yes
- Instant prompt mode: Verbose

### Starship (evaluating)

`starship` is installed and its config is stowed, but p10k is still the active
prompt. To switch: set `ZSH_THEME=""`, drop the `.p10k.zsh` source line and add
`eval "$(starship init zsh)"` at the end of `.zshrc`.

### Handy bits in `.zshrc`

- fzf: `Ctrl-T` files, `Alt-C` dirs, `Ctrl-R` history, `**<Tab>` completion,
  with eza/bat previews and fd as the finder. Own colour theme (made with the
  [fzf theme generator](https://vitormv.github.io/fzf-themes/)).
- [fzf-git](https://github.com/junegunn/fzf-git.sh): `Ctrl-G Ctrl-F/B/T/H/R/...`
- `cd` is zoxide; `ls` is eza.
- `Ctrl-X Ctrl-E` edit the command in `$EDITOR`, `Ctrl-X c` copy command line,
  `Ctrl-X l` clear screen but keep the buffer, `Ctrl-X g c` / `Ctrl-X g c a` git commit templates.
- Global aliases: `NE` (stderr to null), `DN` (stdout to null), `NUL` (both), `JQ` (`| jq`), `L` (`| less`).
- kubectl: `k`, `kg`, `kd`, `ka`, `kdel`, `kl` (logs `-f`), `klo` (logs, no follow), `ke`, `kcns`, ...
- Entering a directory with `.venv` activates it; leaving deactivates.

## tmux

Prefix is `Ctrl-Space`. `|` / `-` split, `h j k l` resize, `m` zoom, `r` reload.
Plugins: vim-tmux-navigator, themepack, resurrect + continuum,
[floax](https://github.com/omerxx/tmux-floax) (`prefix p`) and
[sessionx](https://github.com/omerxx/tmux-sessionx) (`prefix o`).
`prefix I` installs new plugins, `prefix U` updates them.

## Extras not covered by setup.sh

### [Quarto](https://github.com/quarto-dev/quarto-cli)

Scientific publishing (markdown + code); also used for notebook-like work in neovim.

```bash
QUARTO_VERSION=$(curl -s "https://api.github.com/repos/quarto-dev/quarto-cli/releases/latest" | grep -Po '"tag_name": "v\K[^"]*')
curl -Lo ~/quarto.deb "https://github.com/quarto-dev/quarto-cli/releases/download/v${QUARTO_VERSION}/quarto-${QUARTO_VERSION}-linux-amd64.deb"
sudo dpkg -i ~/quarto.deb && rm ~/quarto.deb
```

### [espanso](https://espanso.org)

Not installable through cargo (the `espanso` crate is an unrelated placeholder).
Use the official `.deb` from the espanso website.
