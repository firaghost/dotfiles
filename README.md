<div align="center">

# 👀 The notch that looks back

**Animated anime eyes, live lyrics and a Claude Code buddy for your Hyprland notch.**
Built on Quickshell and the illogical-impulse (ii) shell.

![It feels your music](media/music.gif)

**[▶ Watch the full promo video (1:40)](media/notch-ad.mp4)**

</div>

## What it does

### 🎵 It feels your music
The eyes read the song's lyrics and energy, then chill, vibe, get hyped, tear up at sad lines, fall in love or get angry. Each feeling has its own eye: sunflower, flame, heart, Upper Moon, galaxy and more.

### 🤖 It works with Claude Code
Through Claude Code hooks, the pet shows what Claude is doing: working, thinking, listening, waiting for your answer, done, or broken.

![It works with Claude Code](media/claude.gif)

### 🪟 It knows what you're on
Its eyes take the colour of the app you're using (read from the app's icon) and react to the page: friendly in chats, hooked on YouTube, Six Eyes on code, a hacker squint in the terminal, heart eyes for photos. On password, banking and payment pages it looks away.

![It knows what you're on](media/apps.gif)

### ✨ It has a personality
It peeks while you type a password, gets surprised by new messages, winks now and then, gets dizzy when you shake the cursor and gets sleepy after 11 pm.

![It has a personality](media/personality.gif)

### 👁️ 21 eyes, with real pupils
Sharingan, Mangekyō, Rinnegan, Byakugan, Six Eyes, star, galaxy, crystal, cat, heart, clock, flame and more. Every pupil widens with interest and in the dark, narrows when focused or angry, snaps small in new light and never quite sits still.

![21 eyes](media/eyes.gif)
![Real pupils](media/pupils.gif)

### 🎤 Live lyrics, synced to Spotify
Lyrics scroll in the notch in time with the song (from lrclib), with beat bars and album colours. A pet bubble splits off the notch to vibe along.

![Live lyrics](media/lyrics.gif)

### 📂 Open it up
A full player with synced lyrics, plus pages for Claude, a file shelf and screen tools, today's calendar, system stats and a focus timer.

![Open it up](media/open.gif)

---

## Everything else in this setup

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
