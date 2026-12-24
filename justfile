# Dotfiles tasks. From anywhere: `dot <recipe>` (alias in .zshrc); in ~/.dotfiles: `just <recipe>`.

set shell := ["bash", "-euo", "pipefail", "-c"]

# ~/.ssh must be a real directory: if it didn't exist, stow would link the whole
# directory into the repo and new private keys would end up in the repo.
ssh_dir := "install -d -m 700 ~/.ssh"

# list recipes
default:
    @just --list --unsorted

# link every package into ~
link:
    {{ ssh_dir }}
    stow */

# re-link everything (after adding/removing files inside a package)
relink:
    {{ ssh_dir }}
    stow -R */

# unlink one package, e.g. `dot unlink nushell`
unlink package:
    stow -D {{ package }}

# move an existing config into a new package and link it, e.g. `dot adopt foo ~/.config/foo`
adopt package path:
    #!/usr/bin/env bash
    set -euo pipefail
    src=$(realpath -s "{{ path }}")
    case "$src" in "$HOME"/*) ;; *) echo "{{ path }} is not under \$HOME" >&2; exit 1 ;; esac
    rel=${src#"$HOME"/}
    mkdir -p "{{ package }}/$(dirname "$rel")"
    mv "$src" "{{ package }}/$rel"
    stow "{{ package }}"
    echo "{{ path }} is now {{ package }}/$rel (linked). Review and commit."

# pull, re-link, then upgrade tools and plugins; review and commit the lockfile changes
update:
    git pull --rebase --autostash
    {{ ssh_dir }}
    stow -R */
    mise upgrade
    uv tool upgrade --all
    nvim --headless "+Lazy! sync" +qa
    ya pkg upgrade
    bat cache --build >/dev/null
    @echo && git status --short

# health check of the installed setup (read-only)
doctor:
    .ci/doctor.sh

# lint: shellcheck, shell syntax, secret scan of the whole history
check:
    shellcheck -x setup.sh shell/.profile .githooks/pre-commit .ci/*.sh
    bash -n bash/.bashrc
    zsh -n zsh/.zshrc zsh/.zshenv
    gitleaks git --redact --no-banner --log-level warn .

# run setup.sh on a fresh Ubuntu container (podman/docker), like CI. Tests HEAD.
test-setup:
    .ci/test-setup.sh

# enable this repo's git hooks (gitleaks pre-commit)
hooks:
    git config core.hooksPath .githooks
