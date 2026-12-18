# Hyprland Notch

A Dynamic Island style notch for Hyprland, built on Quickshell and the illogical-impulse (ii) shell: eyes that react to your music, apps and Claude Code, live synced Spotify lyrics, and a full player when you open it.

![The closed notch: lyrics, beat bars and the eyes](docs/media/notch.gif)

![The open notch: player and synced lyrics](docs/media/player.gif)

[![Watch the promo video](docs/media/poster.jpg)](https://firaghost.github.io/hyprland-notch/)

Website: **[firaghost.github.io/hyprland-notch](https://firaghost.github.io/hyprland-notch/)**

## Closed

- Synced lyrics from lrclib, with beat bars and the album's colour.
- A pair of eyes splits off the notch and sits beside it.
- A focus timer, screen recording and mic use show as small pills.

## Open

Player with synced lyrics, Claude Code chats, a file shelf with screen tools, the calendar, system stats and a focus timer.

![Pages](docs/media/pages.gif)

## The eyes

**Music.** They follow the song's lyrics and energy: calm, happy, hyped, sad, crying, in love, angry or dreamy, each with its own eye.

![Music](docs/media/music.gif)

**Claude Code.** Through Claude Code hooks they show whether Claude is working, thinking, waiting for you, done or stuck.

![Claude Code](docs/media/claude.gif)

**Apps.** They take the colour of the app's icon and react to the page: chats, video, code, terminal, design, games, shopping, maps and more. On password, banking and payment pages they look away.

![Apps](docs/media/apps.gif)

**Small things.** They peek while you type a password, widen at new messages, wink, get dizzy when you shake the cursor and get sleepy late at night.

![Small things](docs/media/personality.gif)

**21 eye styles,** and pupils that widen in the dark or with interest, narrow when focused and react to light.

![Eye styles](docs/media/eyes.gif)
![Pupils](docs/media/pupils.gif)

## Also here

- Buddy: a notch page that mirrors Claude Code chats live (status, questions, plan and command approvals).
- Lock screen redesign, a transparent bar and tray tweaks.

## Restore

```bash
git clone https://github.com/firaghost/hyprland-notch ~/hyprland-notch
cd ~/hyprland-notch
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
