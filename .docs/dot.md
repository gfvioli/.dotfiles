# `dot`: dotfiles commands

`dot` is an alias (in `zsh/.zshrc`) for [`just`](https://github.com/casey/just) running
`~/.dotfiles/justfile` from `~/.dotfiles`, so it works from any directory:

```bash
alias dot="just --justfile ~/.dotfiles/justfile --working-directory ~/.dotfiles"
```

Inside `~/.dotfiles` plain `just <recipe>` does the same. The recipes live in
[`justfile`](../justfile); the comment above each one is what `dot` prints.

| Command | What it does | Changes things? |
|---|---|---|
| [`dot`](#dot) | list recipes | no |
| [`dot link`](#dot-link) | link every package into `~` | `~` |
| [`dot relink`](#dot-relink) | re-link every package | `~` |
| [`dot unlink <pkg>`](#dot-unlink-pkg) | remove one package's links | `~` |
| [`dot adopt <pkg> <path>`](#dot-adopt-pkg-path) | move a config into a new package and link it | `~`, repo |
| [`dot update`](#dot-update) | pull + upgrade tools and plugins | `~`, repo, installed tools |
| [`dot bump`](#dot-bump) | open/refresh a PR that bumps `mise.lock` | GitHub (branch + PR) |
| [`dot timer`](#dot-timer) | run `dot bump` weekly | systemd user timer |
| [`dot gnome <save\|load\|diff>`](#dot-gnome-saveloaddiff) | GNOME settings + extensions | dconf / repo |
| [`dot doctor`](#dot-doctor) | health check | no |
| [`dot check`](#dot-check) | lint + secret scan | no |
| [`dot test-setup`](#dot-test-setup) | `setup.sh` on a fresh container | no (container only) |
| [`dot hooks`](#dot-hooks) | enable the pre-commit hook | repo git config |

Useful `just` flags: `dot --show <recipe>` prints a recipe's commands,
`dot --dry-run <recipe>` prints them without running.

---

## `dot`

Lists the recipes with their one-line descriptions.

## `dot link`

Runs `stow */`: links every package (each visible top-level directory) into `~`.
Already-linked packages are left alone, so it's safe to run any time.

If a real file is in the way, stow refuses and names it. Either delete/move
that file, or pull it into the repo with `stow --adopt <pkg>` (from
`~/.dotfiles`) and check `git diff` to see how it differs.

## `dot relink`

Runs `stow -R */`: unlinks and links every package again. Use it after adding,
renaming or removing files inside a package; `dot link` alone won't remove
links to files that no longer exist.

## `dot unlink <pkg>`

Runs `stow -D <pkg>`: removes that package's links from `~`. The files stay in
the repo. Example: `dot unlink nushell`.

## `dot adopt <pkg> <path>`

Brings an existing config under the dotfiles:

```bash
dot adopt foo ~/.config/foo
# ~/.config/foo  ->  ~/.dotfiles/foo/.config/foo, then `stow foo`
```

`<path>` must be inside `$HOME`; it's moved to the same relative place inside
`~/.dotfiles/<pkg>/` and linked back. Review and commit afterwards. If the tool
writes state files into that directory (history, caches), add them to the
repo's `.gitignore`.

## `dot update`

The "keep everything current" routine:

1. `git pull --rebase --autostash` (on the current branch; your uncommitted
   changes are stashed and put back)
2. `stow -R */`
3. `mise upgrade`: upgrades the `"latest"` tools and rewrites `mise.lock`
4. `uv tool upgrade --all`
5. `nvim --headless "+Lazy! sync"`: updates nvim plugins and `lazy-lock.json`
6. `ya pkg upgrade`: yazi plugins (`package.toml`)
7. oh-my-zsh (its own upgrade script), powerlevel10k, zsh-autosuggestions,
   zsh-syntax-highlighting and fzf-git (`git pull --ff-only`; a missing one only warns)
8. `bat cache --build` (themes)
9. `git status`: shows what changed

Then review and commit the lockfiles (`mise.lock`, `lazy-lock.json`,
`package.toml`). If an upgrade breaks something, `git checkout` the old lockfile
and run `mise install` / `:Lazy restore` to go back.

> `mise upgrade` always upgrades the global tools, no matter which directory
> `dot` is called from.

## `dot bump`

Proposes tool upgrades as a pull request instead of applying them:

1. creates a throwaway git worktree of `origin/<current branch>` on the
   `mise-bump` branch, so your live config and installed tools are untouched
2. `mise lock --global --bump` there: newest version for every `"latest"` tool
3. commits, force-pushes `mise-bump` and opens a PR into the current branch, with
   a table of the version changes. If a bump PR is already open it's updated
   instead, so they never pile up.

CI then runs `setup.sh` on a fresh container with the new versions. Merge the PR
if it's green, then on each machine: `git pull && mise install`.

Unlike `dot update`, it only covers mise tools (not nvim/yazi plugins or uv tools).
Needs `gh` logged in and the signing agent unlocked (being logged in to the
desktop is enough).

## `dot timer`

Enables `dot-bump.timer` (from the `systemd` package): `dot bump` every Monday
around 10:00, or at the next login if the machine was off. If a run fails you get
a desktop notification (`dot-bump-failed.service`), so it can't silently stop. Check it with
`systemctl --user list-timers dot-bump.timer`, read the last run with
`journalctl --user -u dot-bump.service`, turn it off with
`systemctl --user disable --now dot-bump.timer`.

## `dot gnome <save|load|diff>`

Runs [`.gnome/gnome.sh`](../.gnome/gnome.sh) for the GNOME settings in
`.gnome/settings.ini`:

- `save`: writes the curated dconf paths and keys (listed at the top of the
  script) to the file, sorted so diffs are readable. Review and commit.
- `load`: installs missing extensions from extensions.gnome.org for the running
  GNOME version, then `dconf load`s the file. It merges: settings not in the file
  are left alone. New extensions are active after the next login.
- `diff`: live settings vs the file.

All three do nothing outside a desktop session (no `dconf` / D-Bus), e.g. in CI.
To track another setting, add its dconf path to the script and `dot gnome save`;
`dconf watch /` shows which keys change while you click around in Settings.

## `dot doctor`

Runs [`.ci/doctor.sh`](../.ci/doctor.sh), a read-only health check:

- **links:** no broken symlinks into the repo; `stow` has nothing left to do;
  `~/.ssh` and `~/.config/systemd/user` are real directories (see below)
- **tools:** nothing missing from mise; core tools on `PATH`; no broken uv tool
  environments (they break when the system Python is upgraded; the fix is printed)
- **shells:** zsh and bash start without printing anything; zsh startup time
- **docker / GNOME:** in the `docker` group; live GNOME settings match
  `.gnome/settings.ini` (WARN otherwise)
- **git:** config parses, pre-commit hook enabled, `user.email` set
- **neovim:** config loads without errors; Python and Node providers work

Each check prints `ok`, `WARN` or `FAIL`. The exit code is the number of FAILs,
so CI fails on any of them; WARNs are informational.

## `dot check`

Lints the repo, the same as the CI `check` job:

- `shellcheck` on `setup.sh`, `.profile`, the git hook and `.ci/*.sh`
- `bash -n` / `zsh -n` syntax checks of the shell configs
- `gitleaks` over the **whole git history** (the pre-commit hook only checks
  what you're committing)

## `dot test-setup`

Runs [`.ci/test-setup.sh`](../.ci/test-setup.sh), the same as the CI `setup` job.
In a fresh `ubuntu:26.04` container (podman, or docker), as a normal sudo user:

1. clones the repo's **committed** state (`HEAD`), so commit first
2. runs `setup.sh` twice; the second run proves it's safe to re-run
3. fails if the repo has uncommitted changes afterwards (an installer
   appending to `.zshrc`/`.profile`, a lockfile rewritten, ...)
4. runs `dot doctor`

Takes ~15 minutes. Set `GITHUB_TOKEN` to avoid GitHub API rate limits while mise
downloads tools, and `IMAGE=...` to try another image.

## `dot hooks`

Runs `git config core.hooksPath .githooks` for this clone, which enables
[`.githooks/pre-commit`](../.githooks/pre-commit): gitleaks scans the staged
changes and blocks the commit if it finds a secret. `setup.sh` does this
already; it's only needed on a clone made some other way.

False positive? Add its fingerprint (printed by gitleaks) to `.gitleaksignore`,
or skip the hook once with `git commit --no-verify`.

---

## Adding a recipe

Add it to `justfile`. The comment on the line above becomes its description:

```just
# say hi
hello name="world":
    echo "hi {{ name }}"
```

Recipes run with `bash -euo pipefail` in `~/.dotfiles`. Anything that isn't a
stow package (scripts, docs) must live in a hidden directory, because
`stow */` links every visible one.

## Directories that must stay real

Stow links the highest directory it can. For `~/.ssh` and
`~/.config/systemd/user` that would be dangerous: if they didn't exist yet, the
whole directory would become a link into the repo, and new private keys or
systemd's `*.wants/` links would be written into it. `link`, `relink`, `update`
and `setup.sh` create them as real directories first, and `dot doctor` fails if
either is ever a symlink.
