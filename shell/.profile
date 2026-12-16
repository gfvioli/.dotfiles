# shellcheck shell=sh
# ~/.profile: login environment, shared by bash and zsh.
#
#   bash (login)  reads ~/.profile directly (there is intentionally no ~/.bash_profile)
#   zsh           reads it from ~/.zshenv
#
# Keep this file POSIX sh and limited to environment variables / PATH.
# Interactive things (aliases, completions, prompts) go in ~/.bashrc / ~/.zshrc.

# --- PATH helpers: add a directory once, and only if it exists ---
_path_prepend() {
    [ -d "$1" ] || return 0
    case ":$PATH:" in
    *":$1:"*) ;;
    *) PATH="$1${PATH:+:$PATH}" ;;
    esac
}
_path_append() {
    [ -d "$1" ] || return 0
    case ":$PATH:" in
    *":$1:"*) ;;
    *) PATH="${PATH:+$PATH:}$1" ;;
    esac
}

# Lowest priority first: each prepend goes in front of the previous one.
_path_append /usr/local/go/bin
_path_append /snap/bin
_path_prepend "$HOME/.juliaup/bin"
_path_prepend "$HOME/.cargo/bin"
# mise shims make mise tools available in non-interactive contexts too
# (scripts, GUI launchers, git hooks). Interactive shells also run `mise activate`.
_path_prepend "${XDG_DATA_HOME:-$HOME/.local/share}/mise/shims"
_path_prepend "$HOME/bin"
_path_prepend "$HOME/.local/bin"
export PATH
unset -f _path_prepend _path_append

# --- Tools ---
export EDITOR="nvim"
export VISUAL="nvim"
export TERMINAL="wezterm"
export BAT_THEME="tokyonight_night"

# Go workspace (module cache, `go install` binaries) out of $HOME
export GOPATH="$HOME/.local/share/go"

# Rust: cache compilations with sccache when it is installed
if command -v sccache >/dev/null 2>&1; then
    export RUSTC_WRAPPER="sccache"
fi

# Perl modules installed with local::lib
case ":${PERL5LIB:-}:" in
*":$HOME/.local/lib/perl5:"*) ;;
*) export PERL5LIB="$HOME/.local/lib/perl5:$HOME/.local/lib/perl5/5.38.2${PERL5LIB:+:$PERL5LIB}" ;;
esac

export OBSIDIAN_VAULT_PATH="$HOME/obsidian_vault/"

# --- bash: also load the interactive config for login shells ---
if [ -n "$BASH_VERSION" ] && [ -f "$HOME/.bashrc" ]; then
    # shellcheck source=/dev/null
    . "$HOME/.bashrc"
fi
