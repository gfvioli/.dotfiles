# dotfiles (Ubuntu)

My Ubuntu setup: zsh + oh-my-zsh + powerlevel10k, zellij, LazyVim, and a pile of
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
   (build libs, zsh, stow, docker, podman, ...), plus the MesloLGS Nerd Font;
2. stows every package (`stow --adopt */`, then `git checkout` so the repo's
   version wins over Ubuntu's default `.bashrc`/`.profile`);
3. installs oh-my-zsh, powerlevel10k, zsh-autosuggestions, zsh-syntax-highlighting
   and makes zsh the login shell;
4. installs rustup and uv, then mise and **every tool in
   `mise/.config/mise/config.toml`**;
5. installs fzf-git, builds bat's theme cache and installs the nvim plugins at
   the commits pinned in `lazy-lock.json`;
6. enables the repo's gitleaks pre-commit hook, adds you to the `docker` group
   and, when run from a GNOME session, applies `.gnome/settings.ini` and installs
   the Tiling Shell extension.

With `-e`/`-f` it writes the git identity to `~/.gitconfig.local` (not tracked).

Afterwards: log out and back in. Optionally `dot timer` for weekly tool-update
PRs (needs `gh auth login` first).

## Layout

Each top-level directory is a stow **package**, laid out exactly as it should
appear under `$HOME`:

```
~/.dotfiles/
├── shell/     .profile                 env vars + PATH, shared by bash and zsh
├── zsh/       .zshenv .zshrc .p10k.zsh
├── bash/      .bashrc .bash_logout
├── git/       .config/git/{config,ignore}
├── mise/      .config/mise/{config.toml,mise.lock}  tool list + pinned versions
├── nvim/      .config/nvim/             LazyVim
├── wezterm/   .config/wezterm/wezterm.lua
├── starship/  .config/starship.toml     (not active yet, p10k is)
├── zellij/    .config/zellij/{config.kdl,themes/}
├── ssh/       .ssh/allowed_signers       public signing key only (never private keys)
├── systemd/   .config/systemd/user/dot-bump.{service,timer}
├── bat/ eza/ gitui/ irust/ lazygit/ nushell/ wiki-tui/ yazi/
│
├── justfile  setup.sh  README.md  LICENSE   not packages, never linked
├── .ci/       doctor.sh, test-setup.sh
├── .docs/     dot.md
├── .gnome/    gnome.sh, settings.ini        GNOME settings (dconf) + extensions
├── .githooks/ pre-commit (gitleaks)
├── .github/   CI workflow
└── .stowrc    --dir=~/.dotfiles --target=~
```

`stow */` treats **every visible directory** as a package, so anything that is not
a package lives in a hidden directory (`.ci/`, `.docs/`, `.gnome/`, `.githooks/`, `.github/`).

## Everyday commands: `dot`

`dot` (an alias for `just` on `~/.dotfiles/justfile`) works from any directory.
Full reference: **[.docs/dot.md](.docs/dot.md)**.

```bash
dot                    # list recipes
dot link               # stow every package
dot relink             # re-link everything (after adding/removing files in a package)
dot unlink nushell     # unlink one package
dot adopt foo ~/.config/foo   # move an existing config into a new package and link it
dot update             # git pull, relink, mise upgrade, uv tools, nvim plugins, yazi plugins
dot doctor             # read-only health check: links, tools, shells, git, nvim
dot check              # shellcheck + syntax + gitleaks over the whole history
dot test-setup         # run setup.sh on a fresh Ubuntu container (podman), like CI
dot bump               # open/refresh a PR that bumps mise.lock; CI tests it
dot timer              # run `dot bump` weekly (systemd user timer)
dot gnome save         # GNOME settings -> .gnome/settings.ini (also: load, diff)
dot hooks              # enable the gitleaks pre-commit hook in this clone
```

After `dot update`, review and commit what changed (`mise.lock`, `lazy-lock.json`,
yazi's `package.toml`).

### Raw stow

Run from `~/.dotfiles` (that's where `.stowrc` is picked up):

```bash
stow */                # link everything
stow -R nvim           # re-link one package (after adding/removing files in it)
stow -D nvim           # unlink one package
stow -n -v zsh         # dry run: show what would happen
stow --adopt zsh       # a real file is in the way: pull it into the repo, then `git diff`
```

Adding a new tool's config by hand (what `dot adopt foo ~/.config/foo` does):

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
| CLI tools | `mise/.config/mise/config.toml` |
| Exact tool versions | `mise/.config/mise/mise.lock` (+ `locks/` for npm deps) |
| Global git ignores | `git/.config/git/ignore` |
| Machine-specific git settings (work email, ...) | `~/.gitconfig.local` (not tracked) |
| zsh completion cache | `~/.cache/zsh/` (safe to delete) |

Installers like uv or rustup like to append lines to `.profile`/`.zshrc`; since
those are symlinks into this repo, check `git diff` after installing something.

## Tools (mise)

Everything that isn't a system library comes from mise: neovim, zellij, fzf,
ripgrep, bat, eza, lazygit, yazi, kubectl, terraform, node, ...

Versions are **pinned** in `mise.lock`: every machine installs exactly what's in
there, even though the config says `"latest"`. Upgrading is a deliberate step:

```bash
mise ls                 # what's installed
mise up --dry-run       # what would be upgraded
mise up                 # upgrade "latest" entries and rewrite mise.lock -> commit it
mise use -g foo         # add a tool (writes config.toml and mise.lock)
mise install            # install whatever is missing (at the locked versions)
```

> `mise up` applies the global config from any directory, so it always upgrades
> these tools, even when run inside some other project.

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
- **Python tools** (pyright, mypy, black, pytest, pre-commit, debugpy, pynvim, ...)
  use the `pypi:` backend: mise installs them with uv on uv's own managed Python,
  so an Ubuntu Python upgrade can't break them (it did, when they were plain uv
  tools). ruff, ty and typos are native binaries.
- Not in mise: **rust** (rustup), **uv** (official installer, `uv self update`),
  **julia** (juliaup), **go** (`/usr/local/go`), **countersign** (uv tool from git), **erys** (uv tool:
  it pins `pyperclip==1.9.0`, which has no wheel, and mise can only lock wheels).

### Update PRs

`dot bump` (weekly via `dot timer`) opens a PR that bumps `mise.lock`; CI tests the
new versions on a fresh container; merge it and `git pull && mise install`.
GitHub can't schedule this itself: scheduled workflows only run on the default
branch (`main`), and this setup lives on `ubuntu`.

## GNOME

`.gnome/settings.ini` holds a curated slice of dconf: dark Yaru theme and fonts,
keyboard layout, wezterm as the default terminal, night light, wallpaper, dock
favourites, enabled extensions, the keybindings freed up for tiling, and Tiling
Shell's layouts and `Alt+hjkl` bindings. Window sizes, recent files and other app
state are left out on purpose (the list is at the top of `.gnome/gnome.sh`).

- `dot gnome save` after changing settings you want to keep, then commit.
- `dot gnome load` applies the file (merge, never deletes) and installs missing
  extensions from extensions.gnome.org; they're active after the next login.
- `dot doctor` warns when the live settings drifted from the file.

Forge is still listed in `enabled-extensions` but isn't installed: it has no
release for GNOME 50 yet.

## Docker

`setup.sh` adds you to the `docker` group so `docker` works without `sudo`.
Being in that group is root-equivalent (anyone in it can mount `/` into a
container); rootless `podman` is installed too if you'd rather not.

## Secrets and CI

- **pre-commit hook** (`.githooks/pre-commit`): gitleaks scans the staged changes
  and blocks the commit if it finds a token/key/password. Enabled per clone with
  `dot hooks` (setup.sh does it). False positive: add the fingerprint to
  `.gitleaksignore`, or bypass once with `git commit --no-verify`.
- **CI** (`.github/workflows/ci.yml`, `ubuntu` branch only): `just check`
  (shellcheck, shell syntax, gitleaks over the full history), and `setup.sh`
  run twice on a fresh Ubuntu 26.04 container followed by `.ci/doctor.sh`. The
  repo must still be clean afterwards, which catches installers writing into
  stowed files. Run the same thing locally with `dot test-setup`.

## Theme: Tokyo Night (night)

Everything uses the *night* variant, with colours from
[folke/tokyonight.nvim](https://github.com/folke/tokyonight.nvim/tree/main/extras)'s extras:
wezterm (`tokyonight_night`), nvim, bat + delta, fzf, lazygit, gitui, eza, yazi,
zellij, nushell, btop (its builtin `tokyo-night`), and `LS_COLORS` via
`vivid generate tokyonight-night`. The starship palette is ready for when the
prompt switches; p10k keeps its own colours.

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
  with eza/bat previews and fd as the finder.
- [fzf-git](https://github.com/junegunn/fzf-git.sh): `Ctrl-G Ctrl-F/B/T/H/R/...`
- `cd` is zoxide; `ls` is eza.
- `Ctrl-X Ctrl-E` edit the command in `$EDITOR`, `Ctrl-X c` copy command line,
  `Ctrl-X l` clear screen but keep the buffer, `Ctrl-X g c` / `Ctrl-X g c a` git commit templates.
- Global aliases: `NE` (stderr to null), `DN` (stdout to null), `NUL` (both), `JQ` (`| jq`), `L` (`| less`).
- kubectl: `k`, `kg`, `kd`, `ka`, `kdel`, `kl` (logs `-f`), `klo` (logs, no follow), `ke`, `kcns`, ...
- Entering a directory with `.venv` activates it; leaving deactivates.

## zellij

Starts in **locked** mode, so every key goes to the app (nvim, ...); `Ctrl g`
unlocks. Then: `p` pane, `t` tab, `r` resize, `m` move, `s` scroll (`e` opens
the scrollback in nvim), `o` session (`w` session manager, `d` detach).
`Alt g` toggles floating panes.

Sessions are resurrected after a restart, including what was on screen in each
pane (`serialize_pane_viewport`). Selections are copied with `wl-copy`.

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
