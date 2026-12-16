. "$HOME/.cargo/env"

# Go workspace (module cache, go install binaries) out of $HOME
export GOPATH="$HOME/.local/share/go"

# Skip Ubuntu's /etc/zsh/zshrc compinit; .zshrc runs its own (with dump in ~/.cache/zsh)
skip_global_compinit=1
