# Desktop dotfiles

My Arch Linux desktop: Hyprland 0.57 (Lua config) and the illogical-impulse "ii" Quickshell shell, customised with:

- **Notch:** lyrics and karaoke, beat bars, spring open/close animation, notification drop.
- **Buddy:** a notch page that mirrors Claude Code chats live (status, questions, plan and command approvals) through Claude Code hooks.
- **Lock screen** redesign, a transparent bar and tray tweaks.

## Restore

```bash
git clone https://github.com/firaghost/dotfiles ~/dotfiles
cd ~/dotfiles
./install.sh              # configs + Claude Code buddy hooks
./install.sh --packages   # also reinstall the packages in packages.txt first (pacman/yay/paru)
```

It moves whatever it replaces into `~/.config/dotfiles-backup-<time>/` first. Your other Claude Code settings and hooks are kept.

## What's where

| Path | Goes to |
|------|---------|
| `config/hypr/` | `~/.config/hypr/` |
| `config/quickshell/ii/` | `~/.config/quickshell/ii/` |
| `claude/buddy-hooks.json` | merged into `~/.claude/settings.json` |
| `packages.txt` | explicitly installed packages (`pacman -Qqe`) |

## Not included

- The lock screen wallpaper (`hyprlock/colors.conf` points to a file in `~/Downloads`) and the `coucou` AppImage started in `hypr/custom/execs.lua`.

## Updating this repo

```bash
cd ~/dotfiles && rsync -a --delete --exclude '*.new' --exclude '*.old' ~/.config/quickshell/ii config/quickshell/ \
  && rsync -a --delete --exclude '*.new' --exclude '*.old' ~/.config/hypr config/ && pacman -Qqe > packages.txt \
  && git add -A && git commit -m "Update" && git push
```
