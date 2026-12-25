#!/usr/bin/env bash
# GNOME settings (dconf) and shell extensions, tracked in .gnome/settings.ini.
#
#   gnome.sh save   write the curated settings below to settings.ini (review + commit)
#   gnome.sh load   install the extensions, then apply settings.ini (merges: keys
#                   not in the file are left alone)
#   gnome.sh diff   show how the live settings differ from settings.ini
#
# Only what's listed below is tracked. Everything else in dconf is app state
# (window sizes, recent files, notification lists) and stays out.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
file="$here/settings.ini"

# Whole directories (recursive).
dirs=(
    /org/gnome/desktop/interface/            # dark theme, fonts
    /org/gnome/desktop/input-sources/        # keyboard layout
    /org/gnome/desktop/wm/keybindings/       # unbound so tiling can use them
    /org/gnome/desktop/wm/preferences/
    /org/gnome/desktop/applications/terminal/ # wezterm
    /org/gnome/desktop/background/
    /org/gnome/desktop/screensaver/
    /org/gnome/desktop/privacy/
    /org/gnome/mutter/                       # edge-tiling off + keybindings
    /org/gnome/settings-daemon/plugins/color/      # night light
    /org/gnome/settings-daemon/plugins/media-keys/ # custom shortcuts
    /org/gnome/shell/keybindings/
    /org/gnome/shell/extensions/tilingshell/
)
# Single keys, from directories that also hold app state.
keys=(
    /org/gnome/shell/enabled-extensions
    /org/gnome/shell/disable-user-extensions
    /org/gnome/shell/favorite-apps # dock
)
# Keys inside those directories that are state, not settings.
skip_keys=(
    last-version-name-installed # tilingshell bookkeeping
    overridden-settings         # tilingshell: runtime backup of settings it overrode
)
# Extensions installed from extensions.gnome.org by `load`.
extensions=(
    tilingshell@ferrarodomenico.com
)

need_session() {
    if ! command -v dconf >/dev/null || [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
        echo "gnome.sh: no dconf / desktop session, skipping" >&2
        exit 0
    fi
}

# Print the curated settings in `dconf dump /` format, sections sorted, so the
# file diffs cleanly.
dump() {
    {
        for d in "${dirs[@]}"; do
            base=${d#/}
            base=${base%/}
            dconf dump "$d" | sed -E "s#^\[/\]\$#[$base]#; t; s#^\[([^]/][^]]*)\]\$#[$base/\1]#"
        done
        for k in "${keys[@]}"; do
            v=$(dconf read "$k")
            [ -n "$v" ] || continue
            dir=${k%/*}
            printf '[%s]\n%s=%s\n\n' "${dir#/}" "${k##*/}" "$v"
        done
    } | SKIP="${skip_keys[*]}" python3 -c '
import os, sys
skip = set(os.environ["SKIP"].split())
sections, cur = {}, None
for line in sys.stdin.read().splitlines():
    if line.startswith("[") and line.endswith("]"):
        cur = sections.setdefault(line[1:-1], {})
    elif line.strip() and cur is not None:
        key, _, value = line.partition("=")
        if key not in skip:
            cur[key] = value
for name in sorted(sections):
    print(f"[{name}]")
    for key in sorted(sections[name]):
        print(f"{key}={sections[name][key]}")
    print()
'
}

install_extensions() {
    command -v gnome-extensions >/dev/null || return 0
    shell=$(gnome-shell --version | grep -oE '[0-9]+' | head -1)
    for uuid in "${extensions[@]}"; do
        if gnome-extensions info "$uuid" >/dev/null 2>&1; then continue; fi
        url=$(curl -fsSL "https://extensions.gnome.org/extension-info/?uuid=$uuid&shell_version=$shell" |
            python3 -c 'import json,sys; print(json.load(sys.stdin)["download_url"])')
        zip=$(mktemp --suffix=.zip)
        curl -fsSL "https://extensions.gnome.org$url" -o "$zip"
        gnome-extensions install --force "$zip"
        rm -f "$zip"
        echo "installed $uuid (active after the next login)"
    done
}

case "${1:-}" in
save)
    need_session
    dump >"$file"
    echo "saved to $file; review with git diff and commit"
    ;;
load)
    need_session
    install_extensions
    dconf load / <"$file"
    echo "applied $file"
    ;;
diff)
    need_session
    diff -u --label settings.ini --label live "$file" <(dump) && echo "no changes"
    ;;
*)
    sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'
    exit 2
    ;;
esac
