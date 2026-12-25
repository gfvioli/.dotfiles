#!/usr/bin/env bash
# ok/warn/fail always return 0, so `test && ok || fail` is a safe if/else in this file.
# shellcheck disable=SC2015
# Health check of the installed dotfiles. Read-only: it never changes anything.
# Lives in .ci/ (hidden) so `stow */` never treats it as a package.
# Used by `just doctor` and by CI after running setup.sh on a fresh container.
# Exit code = number of FAILed checks (WARNs don't fail).
set -uo pipefail

DOTFILES="${DOTFILES:-$HOME/.dotfiles}"
# shellcheck source=/dev/null
. "$HOME/.profile"
cd "$DOTFILES" || exit 1

fails=0
ok() { printf '  \033[32mok\033[0m    %s\n' "$*"; }
warn() { printf '  \033[33mWARN\033[0m  %s\n' "$*"; }
fail() {
    printf '  \033[31mFAIL\033[0m  %s\n' "$*"
    fails=$((fails + 1))
}
# run a command in an interactive shell on a pseudo-terminal; print its output
in_tty() { script -qec "$1" /dev/null 2>&1 | sed 's/\x1b\[[0-9;?]*[a-zA-Z]//g; s/\r//g' | grep -v '^\s*$'; }

echo "links"
broken=$(find "$HOME" -maxdepth 4 -type l -lname "*dotfiles*" ! -exec test -e {} \; -print 2>/dev/null)
[ -z "$broken" ] && ok "no broken symlinks into the repo" || fail "broken symlinks: $broken"
# shellcheck disable=SC2035 # package dirs never start with a dash
pending=$(stow -n -v */ 2>&1 | grep -E '^(LINK|UNLINK|MKDIR)|CONFLICT|existing target' || true)
[ -z "$pending" ] && ok "every package is stowed" || fail "stow has pending work (run: just link):
$pending"

for d in "$HOME/.ssh" "$HOME/.config/systemd/user"; do
    if [ -L "$d" ]; then
        fail "$d is a symlink into the repo: what tools write there would be committed. Make it a real dir."
    else
        ok "$d is a real directory"
    fi
done

echo "tools"
missing=$(mise ls --missing 2>/dev/null | grep -v '^Tool ' || true)
[ -z "$missing" ] && ok "all mise tools installed" || fail "mise tools missing:
$missing"
for t in zsh git stow mise nvim zellij fzf rg fd bat eza vivid lazygit yazi zoxide delta nu gitleaks just uv; do
    command -v "$t" >/dev/null || fail "$t not on PATH"
done
ok "core tools on PATH"
if command -v uv >/dev/null; then
    broken_uv=$(uv tool list 2>&1 | grep -i 'failed' || true)
    [ -z "$broken_uv" ] && ok "uv tools healthy" || fail "broken uv tool environments (python upgraded?):
$broken_uv
    fix: uv tool install --reinstall --managed-python <tool>"
fi

echo "shells"
out=$(in_tty 'zsh -i -c "echo __READY__"')
[ "$out" = "__READY__" ] && ok "zsh starts cleanly" || fail "zsh startup printed:
$out"
start=$(date +%s%N)
script -qec 'zsh -i -c exit' /dev/null >/dev/null 2>&1
ms=$((($(date +%s%N) - start) / 1000000))
[ "$ms" -lt 500 ] && ok "zsh startup ${ms}ms" || warn "zsh startup ${ms}ms (slow)"
out=$(in_tty 'bash -i -c "echo __READY__"')
[ "$out" = "__READY__" ] && ok "bash starts cleanly" || fail "bash startup printed:
$out"

if command -v docker >/dev/null; then
    if [[ " $(id -nG) " == *" docker "* ]]; then
        ok "in the docker group (docker without sudo)"
    else
        warn "not in the docker group: sudo usermod -aG docker \$USER, then log in again"
    fi
fi

if command -v dconf >/dev/null && [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
    if "$DOTFILES/.gnome/gnome.sh" diff >/dev/null 2>&1; then
        ok "GNOME settings match .gnome/settings.ini"
    else
        warn "GNOME settings changed since the last save (dot gnome diff; dot gnome save to keep them)"
    fi
fi

echo "git"
git config --list >/dev/null 2>&1 && ok "git config parses" || fail "git config does not parse"
[ "$(git config --get core.hooksPath)" = ".githooks" ] && ok "pre-commit hook enabled" || warn "hooks not enabled (run: just hooks)"
[ -n "$(git config --get user.email)" ] && ok "git identity set" || warn "no git user.email (put it in ~/.gitconfig.local)"

echo "neovim"
msgs=$(timeout 120 nvim --headless "+lua vim.defer_fn(function()
  local m = vim.api.nvim_exec2('messages', { output = true }).output
  io.stdout:write(('plugins=%d\n%s'):format(#require('lazy').plugins(), m))
  vim.cmd('qa!') end, 3000)" 2>&1)
if grep -qE 'E[0-9]+:|Error|error' <<<"$msgs"; then
    fail "nvim startup errors:
$msgs"
else
    ok "nvim loads ($(echo "$msgs" | head -1))"
fi
health=$(timeout 120 nvim --headless -c 'checkhealth vim.provider' -c 'sleep 2' \
    -c 'lua io.stdout:write(table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n"))' -c 'qa!' 2>/dev/null)
for p in "Python 3" "Node.js"; do
    section=$(echo "$health" | sed -n "/^$p provider/,/provider/p")
    grep -q 'ERROR' <<<"$section" && warn "nvim $p provider has errors (:checkhealth vim.provider)" || ok "nvim $p provider"
done

echo
[ "$fails" -eq 0 ] && echo "all good" || echo "$fails check(s) failed"
exit "$fails"
