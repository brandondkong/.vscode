#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

case "$(uname)" in
    Linux)
        USER_DIR="$HOME/.config/Code - OSS/User"
        CLI="code-oss"
        ;;
    Darwin)
        USER_DIR="$HOME/Library/Application Support/VSCodium/User"
        CLI="codium"
        ;;
    *)
        echo "error: unsupported OS '$(uname)'. Use install.ps1 on Windows."
        exit 1
        ;;
esac

link() {
    local name="$1"
    local src="$REPO_DIR/$name"
    local dest="$USER_DIR/$name"

    [[ -f "$src" ]] || { echo "skip $name (not in repo)"; return; }

    if [[ -L "$dest" && "$(readlink "$dest")" == "$src" ]]; then
        echo "ok   $name (already linked)"
        return
    fi

    if [[ -e "$dest" || -L "$dest" ]]; then
        local backup="$dest.bak.$(date +%Y%m%d-%H%M%S)"
        mv "$dest" "$backup"
        echo "back $name -> $(basename "$backup")"
    fi

    ln -s "$src" "$dest"
    echo "link $name"
}

install_extensions() {
    local list="$REPO_DIR/extensions.txt"
    [[ -f "$list" ]] || { echo "skip extensions (no extensions.txt)"; return; }
    command -v "$CLI" >/dev/null || { echo "skip extensions ($CLI not on PATH)"; return; }

    local installed
    installed="$("$CLI" --list-extensions 2>/dev/null | tr '[:upper:]' '[:lower:]')"

    while IFS= read -r line || [[ -n "$line" ]]; do
        local ext
        ext="$(sed 's/#.*//; s/^[[:space:]]*//; s/[[:space:]]*$//' <<< "$line")"
        [[ -z "$ext" ]] && continue

        if grep -Fxq "$(tr '[:upper:]' '[:lower:]' <<< "$ext")" <<< "$installed"; then
            echo "ok   $ext (already installed)"
        else
            echo "inst $ext"
            if ! "$CLI" --install-extension "$ext" --force >/dev/null 2>&1; then
                echo "fail $ext (not available on this marketplace?)"
            fi
        fi
    done < "$list"
}

mkdir -p "$USER_DIR"
link settings.json
link keybindings.json
install_extensions
echo "done."
