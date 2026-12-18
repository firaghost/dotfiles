#!/usr/bin/env bash
# Puts this desktop back: Hyprland + the ii Quickshell shell (notch, buddy, lock screen) + the Claude Code buddy hooks.
# Anything it replaces is moved to ~/.config/dotfiles-backup-<time>/ first.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
backup="$HOME/.config/dotfiles-backup-$(date +%Y%m%d-%H%M%S)"

if [[ "${1:-}" == "--packages" ]]; then
    # Installs only what pacman/AUR still has; missing ones are listed and skipped
    helper=$(command -v yay || command -v paru || echo "sudo pacman")
    $helper -S --needed $(comm -12 <(sort "$here/packages.txt") <({ pacman -Slq; [[ $helper != "sudo pacman" ]] && $helper -Slq aur 2>/dev/null; } | sort -u)) || true
fi

if command -v hyprctl >/dev/null && [[ "$(hyprctl locked 2>/dev/null)" == "true" ]]; then
    echo "Screen is locked: unlock first, reloading the shell now would kill the lock screen." >&2; exit 1
fi

mkdir -p "$backup" "$HOME/.config/quickshell"
for target in "$HOME/.config/hypr" "$HOME/.config/quickshell/ii"; do
    [[ -e "$target" ]] && mv "$target" "$backup/" && echo "Backed up $target"
done
cp -r "$here/config/hypr" "$HOME/.config/hypr"
cp -r "$here/config/quickshell/ii" "$HOME/.config/quickshell/ii"
# The configs were saved from /home/Firagos: point them at this user's home
grep -rlI "/home/Firagos" "$HOME/.config/hypr" "$HOME/.config/quickshell/ii" | xargs -r sed -i "s#/home/Firagos#$HOME#g"

# Claude Code buddy hooks: merged into ~/.claude/settings.json, other settings kept
if command -v jq >/dev/null; then
    settings="$HOME/.claude/settings.json"; mkdir -p "$HOME/.claude"
    [[ -f "$settings" ]] && cp "$settings" "$backup/claude-settings.json" || echo '{}' > "$settings"
    hooks=$(sed "s#\$HOME#$HOME#g" "$here/claude/buddy-hooks.json")
    jq --argjson b "$hooks" '.hooks = ((.hooks // {}) as $h | reduce ($b.hooks|keys[]) as $k ($h;
        .[$k] = ((.[$k] // []) | map(select(any(.hooks[]; .command|test("scripts/buddy"))|not))) + $b.hooks[$k]))' \
        "$settings" > "$settings.tmp" && mv "$settings.tmp" "$settings"
    echo "Buddy hooks added to $settings"
else
    echo "jq not found: skipped the Claude Code buddy hooks" >&2
fi
echo "Done. Backup: $backup. Log out and back in (or run: hyprctl reload; qs -c ii) to load it."
