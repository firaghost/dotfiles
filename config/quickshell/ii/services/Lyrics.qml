pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common
import qs.modules.common.functions
import QtQuick
import Quickshell
import Quickshell.Io

/**
 * Timed lyrics of the song that is playing, from lrclib.net.
 * Only the title and artist are sent, and never those of ordinary web videos.
 */
Singleton {
    id: root
    readonly property var player: MprisController.activePlayer
    readonly property string song: {
        if (!Config.options.media.lyrics || !player?.trackTitle || !player.trackArtist || !(player.length > 0)) return "";
        const url = `${player.metadata?.["xesam:url"] ?? ""}`;
        const web = /\.(chromium|chrome|firefox|brave|edge|zen|plasma-browser-integration)/i.test(player.dbusName);
        if (web && !/^https:\/\/(music\.youtube|open\.spotify|soundcloud|[a-z]+\.deezer|music\.apple)\.com\//.test(url)) return "";
        return JSON.stringify([StringUtils.cleanMusicTitle(player.trackTitle), player.trackArtist, Math.round(player.length)]);
    }
    property var lines: [] // { time, text }
    property int index: -1
    property bool missing: false // Looked for, not found
    property real heard: 0 // Position the player reported, and when
    property real heardAt: 0
    readonly property bool available: lines.length > 0
    readonly property string line: lines[index]?.text ?? ""

    onSongChanged: {
        lines = [];
        index = -1;
        missing = false;
        heardAt = 0;
        fetchDelay.restart();
    }
    Timer { // Title, artist and length arrive one after the other
        id: fetchDelay
        interval: 600
        onTriggered: if (root.song !== "") root.fetch(root.song, false)
    }

    Timer {
        id: retry
        interval: 5000
        onTriggered: if (root.song !== "" && !root.available) root.fetch(root.song, false)
    }

    function seek(time: real) {
        player.position = time;
        heard = time;
        heardAt = Date.now();
    }

    function parse(text: string): var {
        const result = [];
        for (const row of text.split("\n")) {
            const match = row.match(/^\[(\d+):(\d+(?:\.\d+)?)\]\s*(.*)$/);
            if (!match) continue;
            // Some lyrics time each word: "<00:12.34> Is <00:12.80> this"
            const words = [];
            let text = "";
            for (const part of match[3].split(/(<\d+:\d+(?:\.\d+)?>)/)) {
                const tag = part.match(/^<(\d+):(\d+(?:\.\d+)?)>$/);
                if (tag) words.push({ time: Number(tag[1]) * 60 + Number(tag[2]), at: text.length });
                else text += /\s$/.test(text) ? part.replace(/^\s+/, "") : part; // One space between words
            }
            const lead = text.match(/^\s*/)[0].length;
            result.push({ time: Number(match[1]) * 60 + Number(match[2]), text: text.trim(), words: words.map(w => ({ time: w.time, at: Math.max(0, w.at - lead) })) });
        }
        return result;
    }

    // Second try is looser: no "(feat. …)" or "- Remastered", first artist only
    function fetch(song: string, loose: bool) {
        const [title, artist, length] = JSON.parse(song);
        const name = loose ? title.replace(/\s*[(\[].*?[)\]]/g, "").replace(/\s+-\s.*$/, "") : title;
        const query = loose ? `q=${encodeURIComponent(`${name} ${artist.split(/,|&| feat/)[0].trim()}`)}` : `track_name=${encodeURIComponent(name)}&artist_name=${encodeURIComponent(artist)}`;
        const request = new XMLHttpRequest();
        request.onreadystatechange = () => {
            if (request.readyState !== XMLHttpRequest.DONE || song !== root.song) return;
            if (request.status === 0 || request.status === 429 || request.status >= 500) return retry.restart(); // Offline or server trouble: try again, not "no lyrics"
            try {
                const off = item => Math.abs(item.duration - length);
                const best = JSON.parse(request.responseText || "[]").filter(item => item.syncedLyrics && off(item) <= 4).sort((a, b) => off(a) - off(b))[0];
                if (best) root.lines = root.parse(best.syncedLyrics);
                else if (!loose) root.fetch(song, true);
                else root.missing = true;
            } catch (e) {
                console.log("[Lyrics] Unreadable answer:", e);
            }
        };
        request.open("GET", `https://lrclib.net/api/search?${query}`);
        request.send();
    }

    Timer { // The player itself knows best where it is; the estimate here drifts and misses skips
        interval: 2000
        repeat: true
        running: root.available
        triggeredOnStart: true
        onTriggered: ask.running = true
    }
    Process {
        id: ask
        command: ["busctl", "--user", "get-property", root.player?.dbusName ?? "", "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player", "Position"]
        stdout: StdioCollector {
            onStreamFinished: {
                const position = Number(text.trim().split(" ")[1]) / 1e6;
                if (!(position >= 0)) return;
                const frozen = position === root.heard && MprisController.isPlaying; // Some players never update it
                root.heard = position;
                root.heardAt = frozen ? 0 : Date.now();
            }
        }
    }
    Connections {
        target: MprisController
        function onIsPlayingChanged() {
            if (root.available) ask.running = true;
        }
    }

    // Where the song is right now, without the head start the line gets
    function now(): real {
        if (heardAt <= 0) return player?.position ?? 0;
        return heard + (MprisController.isPlaying ? (Date.now() - heardAt) / 1000 : 0);
    }
    // How many letters of the current line have been sung by now
    function sung(): real {
        const current = lines[index];
        if (!current) return 0;
        const t = now(), size = current.text.length;
        const end = lines[index + 1]?.time ?? current.time + 5;
        const words = current.words.filter(w => w.at < size);
        if (words.length > 0) {
            const k = words.filter(w => w.time <= t).length - 1;
            if (k < 0) return 0;
            const nextTime = words[k + 1]?.time ?? Math.min(end, words[k].time + 1);
            const nextAt = words[k + 1]?.at ?? size;
            return words[k].at + (nextAt - words[k].at) * Math.min(1, Math.max(0, (t - words[k].time) / Math.max(0.05, nextTime - words[k].time)));
        }
        return size; // Without word times any sweep would be a guess: the whole line lights up on time instead
    }

    Timer {
        interval: 200
        repeat: true
        running: root.available && MprisController.isPlaying
        triggeredOnStart: true
        onTriggered: {
            const now = (root.heardAt > 0 ? root.heard + (Date.now() - root.heardAt) / 1000 : root.player.position) + 0.25; // Slightly early reads as on time
            root.index = root.lines.filter(line => line.time <= now).length - 1;
        }
    }
}
