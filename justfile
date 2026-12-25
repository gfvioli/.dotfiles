# Dotfiles tasks. From anywhere: `dot <recipe>` (alias in .zshrc); in ~/.dotfiles: `just <recipe>`.

set shell := ["bash", "-euo", "pipefail", "-c"]

# Directories that must be real (not stow-folded symlinks into the repo): new private
# keys go to ~/.ssh, and `systemctl --user enable` writes *.wants/ links into
# ~/.config/systemd/user. If they didn't exist, stow would link the whole directory.
real_dirs := "install -d -m 700 ~/.ssh && mkdir -p ~/.config/systemd/user"

# list recipes
default:
    @just --list --unsorted

# link every package into ~
link:
    {{ real_dirs }}
    stow */

# re-link everything (after adding/removing files inside a package)
relink:
    {{ real_dirs }}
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

# pull, re-link, then upgrade tools, nvim/yazi/zsh plugins; review and commit lockfile changes
update:
    git pull --rebase --autostash
    {{ real_dirs }}
    stow -R */
    mise upgrade
    uv tool upgrade --all
    nvim --headless "+Lazy! sync" +qa
    ya pkg upgrade
    ZSH=~/.oh-my-zsh zsh ~/.oh-my-zsh/tools/upgrade.sh >/dev/null
    for d in ~/.oh-my-zsh/custom/themes/powerlevel10k ~/.oh-my-zsh/custom/plugins/zsh-autosuggestions ~/.oh-my-zsh/custom/plugins/zsh-syntax-highlighting ~/code/ext/fzf-git.sh; do \
        [ -d "$d" ] && git -C "$d" pull -q --ff-only || echo "WARNING: could not update $d"; \
    done
    bat cache --build >/dev/null
    @echo && git status --short

# open (or refresh) a PR that bumps mise.lock to the newest versions; CI tests it
bump:
    #!/usr/bin/env bash
    set -euo pipefail
    # Works in a throwaway worktree, so the live config (and installed tools) are untouched.
    base=$(git branch --show-current)
    branch=mise-bump
    lock=mise/.config/mise/mise.lock
    git fetch -q origin "$base"
    wt=$(mktemp -d)
    trap 'git worktree remove --force "$wt" 2>/dev/null || true; rm -rf "$wt"' EXIT
    git worktree add -q -B "$branch" "$wt" "origin/$base"
    export MISE_GLOBAL_CONFIG_FILE="$wt/mise/.config/mise/config.toml"
    changes=$(mise lock --global --bump --platform linux-x64 --dry-run --json)
    if [ "$(jq length <<<"$changes")" -eq 0 ]; then
        echo "mise.lock is up to date, nothing to propose"
        exit 0
    fi
    # only the tools that changed: bumping everything rewrites the exclude-newer
    # timestamp in every pypi tool's uv.lock sidecar, for no real change
    mapfile -t tools < <(jq -r '.[].name' <<<"$changes")
    mise lock --global --bump --platform linux-x64 "${tools[@]}" >/dev/null
    table=$(jq -r '"| tool | from | to |\n|---|---|---|", (.[] | "| \(.name) | \(.old_versions | join(", ")) | \(.new_versions | join(", ")) |")' <<<"$changes")
    cd "$wt"
    git add -A mise
    git commit -q -m "mise: bump $(jq length <<<"$changes") tool versions" -m "$table"
    git push -q --force origin "$branch"
    body="Bumps \`$lock\` (\`dot bump\`). CI runs setup.sh on a fresh container with these versions.
    After merging: \`git pull && mise install\`.

    $table"
    if gh pr view "$branch" --json state -q .state 2>/dev/null | grep -qx OPEN; then
        gh pr edit "$branch" --body "$body" >/dev/null
        echo "updated: $(gh pr view "$branch" --json url -q .url)"
    else
        gh pr create --base "$base" --head "$branch" --title "mise: bump tool versions" --body "$body"
    fi

# GNOME settings + extensions: `dot gnome save` (live -> .gnome/settings.ini), `load`, `diff`
gnome action:
    .gnome/gnome.sh {{ action }}

# health check of the installed setup (read-only)
doctor:
    .ci/doctor.sh

# lint: shellcheck, shell syntax, secret scan of the whole history
check:
    shellcheck -x setup.sh shell/.profile .githooks/pre-commit .ci/*.sh .gnome/gnome.sh
    bash -n bash/.bashrc
    zsh -n zsh/.zshrc zsh/.zshenv
    gitleaks git --redact --no-banner --log-level warn .

# run setup.sh on a fresh Ubuntu container (podman/docker), like CI. Tests HEAD.
test-setup:
    .ci/test-setup.sh

# enable the weekly `dot bump` timer (systemd user unit, Mondays ~10:00)
timer:
    systemctl --user daemon-reload
    systemctl --user enable --now dot-bump.timer
    systemctl --user list-timers dot-bump.timer

# enable this repo's git hooks (gitleaks pre-commit)
hooks:
    git config core.hooksPath .githooks
