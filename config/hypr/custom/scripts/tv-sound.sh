#!/usr/bin/env bash
# tv-sound.sh on|off: send sound to the TV, or back to where it was before
set -eu
saved="$XDG_RUNTIME_DIR/tv-sound-previous"
card=$(pactl -f json list cards | jq -r 'first(.[]|select(.name|startswith("alsa_card.pci")))|.name')
if [ "$1" = on ]; then
    [ -e "$saved" ] && exit 0
    for _ in 1 2 3 4 5; do # the TV's audio shows up a moment after its picture
        profile=$(pactl -f json list cards | jq -r --arg c "$card" '[.[]|select(.name==$c)|.profiles|to_entries[]|select((.key|test("hdmi-stereo")) and .value.available)]|max_by(.value.priority)|.key // empty')
        [ -n "$profile" ] && break
        sleep 1
    done
    [ -n "$profile" ] || { notify-send -a 'TV mode' 'No sound output found on the TV'; exit 1; }
    { pactl get-default-sink; pactl -f json list cards | jq -r --arg c "$card" '.[]|select(.name==$c)|.active_profile'; } > "$saved"
    pactl set-card-profile "$card" "$profile"
    sleep 1
    pactl set-default-sink "$(pactl list short sinks | awk '/hdmi/{print $2; exit}')"
else
    [ -e "$saved" ] || exit 0
    { read -r sink; read -r profile; } < "$saved"
    rm "$saved"
    pactl set-card-profile "$card" "$profile"
    sleep 1
    pactl set-default-sink "$sink"
fi
