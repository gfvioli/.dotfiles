#!/usr/bin/env bash
# Bootstrap a fresh Ubuntu machine with my dotfiles and tools.
# Usage: ./setup.sh [-e email] [-f "Full Name"]
#   -e/-f write a machine-local git identity to ~/.gitconfig.local (optional).
# Safe to re-run: every step skips work that is already done.
set -euo pipefail

DOTFILES="$HOME/.dotfiles"
email=""
fullname=""
while getopts "e:f:" flag; do
    case "$flag" in
    e) email=${OPTARG} ;;
    f) fullname=${OPTARG} ;;
    *) echo "Usage: $0 [-e email] [-f \"Full Name\"]" && exit 1 ;;
    esac
done

step() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
clone() { # clone <url> <dir> [git clone args...]: skip if already there
    local url=$1 dir=$2
    shift 2
    [ -d "$dir" ] || git clone "$@" "$url" "$dir"
}

# ---------------------------------------------------------------------------
step "apt repositories (docker, doppler, git ppa)"
# ---------------------------------------------------------------------------
sudo apt-get update
sudo apt-get install -y ca-certificates curl wget gpg software-properties-common
sudo install -m 0755 -d /etc/apt/keyrings

## Docker
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc
sudo tee /etc/apt/sources.list.d/docker.sources >/dev/null <<EOF
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")
Components: stable
Signed-By: /etc/apt/keyrings/docker.asc
EOF

## Doppler
curl -sLf --retry 3 --tlsv1.2 --proto "=https" 'https://packages.doppler.com/public/cli/gpg.DE2A7741A397C129.key' |
    sudo gpg --batch --yes --dearmor -o /usr/share/keyrings/doppler-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/doppler-archive-keyring.gpg] https://packages.doppler.com/public/cli/deb/debian any-version main" |
    sudo tee /etc/apt/sources.list.d/doppler-cli.list >/dev/null

## Git (latest stable)
sudo add-apt-repository -y ppa:git-core/ppa

# ---------------------------------------------------------------------------
step "apt packages (system libs, shells, containers)"
# ---------------------------------------------------------------------------
# CLI tools are NOT installed here: they come from mise (see mise/.config/mise/config.toml).
# The -dev libraries are needed for anything mise/cargo/uv has to compile.
sudo apt-get update
sudo apt-get install -y \
    build-essential make cmake pkg-config unzip xz-utils \
    libssl-dev zlib1g-dev libbz2-dev libreadline-dev libsqlite3-dev libncurses-dev \
    libffi-dev liblzma-dev libxml2-dev libxmlsec1-dev tk-dev llvm libclang-dev \
    libasound2-dev libpulse-dev libdbus-1-dev \
    git stow zsh python3-venv pass btop wl-clipboard fontconfig \
    docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin podman \
    doppler
sudo apt-get autoremove -y

# ---------------------------------------------------------------------------
step "Nerd Font (MesloLGS, used by wezterm)"
# ---------------------------------------------------------------------------
if [ -z "$(fc-list "MesloLGS Nerd Font Mono")" ]; then
    mkdir -p ~/.local/share/fonts/Meslo
    curl -fsSL https://github.com/ryanoasis/nerd-fonts/releases/latest/download/Meslo.tar.xz |
        tar -xJ -C ~/.local/share/fonts/Meslo
    fc-cache -f ~/.local/share/fonts
fi

# ---------------------------------------------------------------------------
step "dotfiles"
# ---------------------------------------------------------------------------
clone https://github.com/gfvioli/.dotfiles.git "$DOTFILES"
cd "$DOTFILES"
# These must be real dirs before stowing, or stow would link the whole directory into
# the repo: ~/.ssh (later private keys) and ~/.config/systemd/user (*.wants/ links)
install -d -m 700 ~/.ssh
mkdir -p ~/.config/systemd/user
# --adopt moves conflicting files (Ubuntu's default ~/.bashrc, ~/.profile, ...) into
# the repo so stow can link them; `git checkout` then restores the repo's version.
# shellcheck disable=SC2035 # package dirs never start with a dash
stow --adopt */
git checkout -- .
# secret scan before every commit in this repo (.githooks/pre-commit, needs gitleaks from mise)
git config core.hooksPath .githooks
cd ~

if [ -n "$email" ] || [ -n "$fullname" ]; then
    [ -n "$fullname" ] && git config -f ~/.gitconfig.local user.name "$fullname"
    [ -n "$email" ] && git config -f ~/.gitconfig.local user.email "$email"
    echo "wrote ~/.gitconfig.local"
fi

# ---------------------------------------------------------------------------
step "zsh: oh-my-zsh, powerlevel10k, plugins"
# ---------------------------------------------------------------------------
# RUNZSH=no: don't switch into zsh (would halt this script); KEEP_ZSHRC: keep the stowed .zshrc
if [ ! -d ~/.oh-my-zsh ]; then
    RUNZSH=no KEEP_ZSHRC=yes sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
fi
ZSH_CUSTOM=${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}
clone https://github.com/romkatv/powerlevel10k.git "$ZSH_CUSTOM/themes/powerlevel10k" --depth=1
clone https://github.com/zsh-users/zsh-autosuggestions "$ZSH_CUSTOM/plugins/zsh-autosuggestions"
clone https://github.com/zsh-users/zsh-syntax-highlighting.git "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting"
me=$(id -un)
# docker without sudo. Note: membership of the docker group is root-equivalent on
# this machine (anyone in it can mount / into a container). Applies at next login.
if getent group docker >/dev/null && [[ " $(id -nG "$me") " != *" docker "* ]]; then
    sudo usermod -aG docker "$me"
fi
[ "$(getent passwd "$me" | cut -d: -f7)" = "$(command -v zsh)" ] || sudo chsh -s "$(command -v zsh)" "$me"

# ---------------------------------------------------------------------------
step "rust (rustup) + uv"
# ---------------------------------------------------------------------------
# --no-modify-path / UV_NO_MODIFY_PATH: PATH is already handled in ~/.profile, and the
# rc files are symlinks into this repo, so installers must not append to them.
if [ ! -x ~/.cargo/bin/rustup ]; then
    curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path
fi
if [ ! -x ~/.local/bin/uv ]; then
    curl -LsSf https://astral.sh/uv/install.sh | env UV_NO_MODIFY_PATH=1 sh
fi
# erys is a uv tool, not a mise one: it pins pyperclip==1.9.0, which has no wheel, and
# mise can't lock packages that need building (it warns on every install). Managed
# python 3.13: a system python upgrade can't break it, and its pinned pillow==11.3.0
# has no wheels for newer pythons (building it needs libjpeg headers).
~/.local/bin/uv tool install --managed-python --python 3.13 erys ||
    echo "WARNING: erys failed to install (optional)"

# ---------------------------------------------------------------------------
step "mise + every CLI tool (mise/.config/mise/config.toml)"
# ---------------------------------------------------------------------------
[ -x ~/.local/bin/mise ] || curl -fsSL https://mise.run | sh
# load PATH (cargo, ~/.local/bin, mise shims) into this script
set +u
# shellcheck source=/dev/null
. ~/.profile
set -u
# cargo-binstall first, so the `cargo:` tools download binaries instead of compiling
mise install -y cargo-binstall
mise install -y || echo "WARNING: some mise tools failed, re-run 'mise install' to see which"
# reload PATH: the mise shims dir did not exist the first time ~/.profile ran
set +u
# shellcheck source=/dev/null
. ~/.profile
set -u

# ---------------------------------------------------------------------------
step "fzf-git, bat theme cache, neovim plugins"
# ---------------------------------------------------------------------------
clone https://github.com/junegunn/fzf-git.sh.git ~/code/ext/fzf-git.sh
bat cache --build
# Install nvim plugins at the versions in lazy-lock.json. On a first run lazy.nvim
# installs in rounds and rewrites the lockfile in between, dropping the pins of plugins
# it hasn't discovered yet (LazyVim extras), which then get installed at HEAD. So: let
# it install, put the committed lockfile back, and restore every plugin to it.
# (Only if the lockfile had no uncommitted changes, to never discard yours.)
lazylock=nvim/.config/nvim/lazy-lock.json
lock_was_clean=$(git -C "$DOTFILES" diff --quiet -- "$lazylock" && echo yes || echo no)
nvim --headless +qa || true
if [ "$lock_was_clean" = yes ]; then
    git -C "$DOTFILES" checkout -- "$lazylock"
fi
nvim --headless "+Lazy! restore" +qa || echo "WARNING: nvim plugin restore failed, open nvim and run :Lazy restore"

# ---------------------------------------------------------------------------
step "GNOME settings and extensions (.gnome/settings.ini)"
# ---------------------------------------------------------------------------
# skips itself when not run from a desktop session
"$DOTFILES/.gnome/gnome.sh" load || echo "WARNING: could not apply GNOME settings"

echo
echo "Done! Log out and back in (or run 'exec zsh') to start using zsh."
