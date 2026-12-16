#!/usr/bin/env bash
# Bootstrap a fresh Ubuntu machine with my dotfiles and tools.
# Usage: ./setup.sh [-e email] [-f "Full Name"]
cd ~

# Argument setting
email=""
fullname=""
while getopts "e:f:" flag; do
    case "$flag" in
    e) email=${OPTARG} ;;
    f) fullname=${OPTARG} ;;
    *) echo "Usage: $0 [-e email] [-f \"Full Name\"]" && exit 1 ;;
    esac
done

echo "Full Name: $fullname"
echo "Email: $email"

# Installing essentials
echo "Adding keyrings, repositories and binaries..."

## Docker
# Add Docker's official GPG key:
sudo apt update
sudo apt install -y ca-certificates curl wget gpg software-properties-common
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc

# Add the repository to Apt sources:
sudo tee /etc/apt/sources.list.d/docker.sources <<EOF
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")
Components: stable
Signed-By: /etc/apt/keyrings/docker.asc
EOF

## Doppler
curl -sLf --retry 3 --tlsv1.2 --proto "=https" 'https://packages.doppler.com/public/cli/gpg.DE2A7741A397C129.key' | sudo gpg --dearmor -o /usr/share/keyrings/doppler-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/doppler-archive-keyring.gpg] https://packages.doppler.com/public/cli/deb/debian any-version main" | sudo tee /etc/apt/sources.list.d/doppler-cli.list

## eza
wget -qO- https://raw.githubusercontent.com/eza-community/eza/main/deb.asc | sudo gpg --dearmor -o /etc/apt/keyrings/gierens.gpg
echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/gierens.gpg] http://deb.gierens.de stable main" | sudo tee /etc/apt/sources.list.d/gierens.list
sudo chmod 644 /etc/apt/keyrings/gierens.gpg /etc/apt/sources.list.d/gierens.list

## Git
sudo add-apt-repository -y ppa:git-core/ppa

## NodeJS
curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -

## Helm
sudo apt install -y apt-transport-https
curl -fsSL https://packages.buildkite.com/helm-linux/helm-debian/gpgkey | gpg --dearmor | sudo tee /usr/share/keyrings/helm.gpg >/dev/null
echo "deb [signed-by=/usr/share/keyrings/helm.gpg] https://packages.buildkite.com/helm-linux/helm-debian/any/ any main" | sudo tee /etc/apt/sources.list.d/helm-stable-debian.list

## Now installing all packages
echo "Updating repositories & packages..."
sudo apt-get update -y
sudo apt-get install -y build-essential libasound2-dev libssl-dev zlib1g-dev libbz2-dev \
    libreadline-dev libsqlite3-dev wget curl llvm libncurses-dev libclang-dev \
    xz-utils tk-dev libffi-dev liblzma-dev make libxml2-dev libxmlsec1-dev \
    ninja-build gettext cmake unzip gpg zsh stow git eza nodejs helm docker-ce \
    docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin podman \
    doppler pass jq tmux btop wl-clipboard
sudo apt autoremove -y

# cloning the .dotfiles github repo
# (~/.profile is NOT tracked in the repo, so keep the machine's own copy)
git clone https://github.com/gfvioli/.dotfiles.git
rm -rf ~/.bash_logout ~/.bash_profile ~/.bashrc ~/.gitconfig ~/.zshrc
cd ~/.dotfiles && stow .
cd ~

# now install oh-my-zsh and its plugins
# --unattended: don't switch into zsh (that would halt this script); KEEP_ZSHRC: keep the stowed .zshrc
RUNZSH=no KEEP_ZSHRC=yes sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
git clone --depth=1 https://github.com/romkatv/powerlevel10k.git ${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/themes/powerlevel10k
git clone https://github.com/zsh-users/zsh-autosuggestions ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zsh-autosuggestions
git clone https://github.com/zsh-users/zsh-syntax-highlighting.git ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zsh-syntax-highlighting
sudo chsh -s "$(which zsh)" "$USER"

# fzf (binary + shell scripts sourced from .zshrc) and fzf-git
git clone --depth 1 https://github.com/junegunn/fzf.git ~/.fzf
~/.fzf/install --bin
sudo install ~/.fzf/bin/fzf /usr/local/bin/fzf
git clone https://github.com/junegunn/fzf-git.sh.git ~/code/ext/fzf-git.sh

# tmux plugin manager (then press prefix + I inside tmux to install plugins)
git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm

# Installing Rust and all the tools build with it
## Installing Rust itself (non-interactive) and load cargo into this shell
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
. "$HOME/.cargo/env"

## Install sccache to speed up compiles
cargo install sccache --locked
export RUSTC_WRAPPER=sccache

## Install cargo binstall to install tools without having to compile them
cargo install cargo-binstall --locked

## Installing all cargo tools
cargo binstall -y zoxide fd-find ripgrep git-delta tlrc mprocs speedtest-rs zellij irust bacon \
    starship dua du-dust rusty-man ripgrep_all hyperfine tokei mask just presenterm kondo bob-nvim \
    espanso fselect cargo-info ncspot gitui wiki-tui jj-cli
cargo binstall -y --locked bat yazi-fm yazi-cli nu xh

## Adding BAT theme
mkdir -p "$(bat --config-dir)/themes"
cd "$(bat --config-dir)/themes"
curl -O https://raw.githubusercontent.com/folke/tokyonight.nvim/main/extras/sublime/tokyonight_night.tmTheme
bat cache --build
cd ~

# uv via the official installer (creates ~/.local/bin/env, which .zshrc sources)
curl -LsSf https://astral.sh/uv/install.sh | sh
. "$HOME/.local/bin/env"

# mise + all tools in ~/.config/mise/config.toml (stowed from the dotfiles:
# kubectl, helm, terraform, k9s, duckdb, jq, yq, node, ...)
curl https://mise.run | sh
~/.local/bin/mise install -y

# Installing neovim
cd ~
git clone https://github.com/neovim/neovim
cd neovim && git checkout stable
make CMAKE_BUILD_TYPE=RelWithDebInfo
sudo make install
cd ~

# Installing the fuck
uv tool install thefuck

# Installing lazygit
install_update_lazygit() {
    LAZYGIT_VERSION=$(curl -s "https://api.github.com/repos/jesseduffield/lazygit/releases/latest" | grep -Po '"tag_name": "v\K[^"]*')
    curl -Lo lazygit.tar.gz "https://github.com/jesseduffield/lazygit/releases/latest/download/lazygit_${LAZYGIT_VERSION}_Linux_x86_64.tar.gz"
    tar xf lazygit.tar.gz lazygit
    sudo install lazygit /usr/local/bin
    rm -f lazygit lazygit.tar.gz
}

install_update_lazygit

echo "Done! Log out and back in (or run 'exec zsh') to start using zsh."
