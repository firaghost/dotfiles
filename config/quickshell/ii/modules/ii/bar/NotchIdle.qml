pragma ComponentBehavior: Bound
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import QtQuick.Window
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// The buddy's face: anime eyes after Naruto's (Sharingan, Rinnegan, Sage...), drawn the way anime eyes
// are drawn (heavy lash line with a flick, iris tucked under the lid, highlights). Each mood is a real
// expression: happy ^ ^ with blush, angry slanted lids, focused squint, wide-eyed when it needs you,
// > < while you type a password. It follows the pointer, and wiggling the pointer over it pets it.
Item {
    id: root
    property real unit: 1 // Size of the face
    readonly property bool big: unit > 1.5
    property bool awake: true // Shown at all
    property bool curious: false // The pointer is near
    property bool showText: true // Off where the face stands alone
    property real look: 0 // -1, 0 or 1
    property string mood: Buddy.mood // The lock screen sets its own
    readonly property bool idle: mood === "idle"
    readonly property int hour: DateTime.clock.hours
    readonly property bool sleepy: idle && (hour >= 23 || hour < 6) && !curious && !petting.hovered
    readonly property bool labelled: showText && !idle && mood !== "love" && Buddy.text !== ""
    property color accent: Buddy.accent
    property color backdrop: Appearance.colors.colNotch // What it sits on: lids and outline are drawn in it
    property string quirk: "" // A passing expression: wink, squint, wide, dizzy, bored, feel, peek, peekOne
    // Music (mood "vibe"): cava's levels (bass first, 0-1000). It finds the beats and the tempo in them
    // and reads the song's energy to match its vibe: chill (heavy lids), groove, or hype (wide eyes).
    // It never bounces: the eyes glance slowly every few bars
    property var levels: []
    property color albumTint: "#FF6EB4" // The album art's colour: its eyes take it
    property real energy: 0.3
    property real bassAverage: 0
    property real lastBeat: 0
    property real beatGap: 520 // ms between beats, measured
    property int beats: 0
    property real danceLook: 0 // Where the eyes rest while it listens: drifts every eight beats
    Behavior on danceLook { NumberAnimation { duration: 1400; easing.type: Easing.InOutSine } }
    property bool calm: false // The music pet: no pops, hops or shakes, all day in the corner of the eye
    readonly property string vibeStyle: energy < 0.24 ? "chill" : energy > 0.46 ? "hype" : "groove"
    onLevelsChanged: {
        if (mood !== "vibe" || !levels.length) return;
        const bass = Math.min(1, levels[0] / 900), mean = Math.min(1, levels.reduce((a, b) => a + b, 0) / levels.length / 900);
        energy = energy * 0.985 + mean * 0.015;
        const now = Date.now(), gap = now - lastBeat;
        if (bass > bassAverage * 1.3 + 0.07 && gap > 250) {
            if (gap < 1100) beatGap = beatGap * 0.8 + gap * 0.2;
            lastBeat = now;
            if (mean > 0.8 && energy < 0.55 && quirk === "" && !calm) react("drop", 2200); // The drop: star eyes
            if (++beats % 8 === 0) { // Every two bars: a slow glance the other way, and maybe a blink
                danceLook = danceLook > 0 ? -0.35 : 0.35;
                if (Math.random() < 0.4 && quirk === "") blink.restart();
            }
        }
        bassAverage = bassAverage * 0.9 + bass * 0.1;
    }

    // Feelings while it listens (mood "vibe"), shown with the eyes alone: lids, lower lids, irises, tears,
    // sparkle and gaze, never by moving. The lyrics say what the song feels (the whole song for its mood,
    // the line being sung for a moment), the sound says how strongly; without lyrics the sound alone decides.
    // Word lists are hand-written; common words that mislead count half
    readonly property var lexicon: ({
        sad: ["cry", "crying", "cried", "tears", "tear", "sad", "lonely", "alone", "broken", "hurt", "hurts", "pain", "miss", "missing", "goodbye", "gone", "lost", "empty", "sorry", "depressed", "regret", "heartbreak", "bleed", "numb", "sorrow", "grief", "hopeless", "tired", "die", "dying", "ashamed", "scars", "wrong"],
        love: ["love", "loved", "loving", "lover", "baby", "babe", "darling", "kiss", "heart", "forever", "sweetheart", "honey", "adore", "mine", "romance", "crush", "hug", "beautiful", "angel", "bae", "cuddle", "together", "always"],
        joy: ["happy", "joy", "smile", "smiling", "fun", "party", "dance", "dancing", "celebrate", "sunshine", "good", "great", "laugh", "laughing", "vibes", "glow", "blessed", "paradise", "free", "bliss", "cheers", "sun", "summer", "alive", "shine"],
        hype: ["hype", "energy", "turn", "bang", "drop", "flex", "money", "racks", "bands", "gang", "lets", "go", "fire", "savage", "goat", "wild", "rage", "stack", "lit", "loud", "jump", "up", "run"],
        angry: ["angry", "mad", "hate", "rage", "fight", "enemy", "beef", "war", "revenge", "betray", "liar", "pissed", "shoot", "threat", "blood", "fake", "lie", "lies", "kill", "break", "leave", "enough", "sick", "done"],
        chill: ["chill", "calm", "relax", "slow", "easy", "breeze", "night", "drive", "quiet", "peace", "lazy", "float", "smooth", "mellow", "lowkey", "rain", "sunset", "dream", "dreams", "dreamy", "sleep", "soft", "stars", "moon", "ocean"]
    })
    readonly property var weak: ["up", "run", "go", "turn", "good", "mine", "always", "night", "slow", "break", "die", "done", "leave", "wrong", "heart", "sun", "stars"]
    function scoreOf(text: string): var {
        const words = text.toLowerCase().replace(/[’']/g, "").replace(/[^a-z]+/g, " ").trim().split(" ");
        const count = {};
        for (const w of words) count[w] = (count[w] ?? 0) + 1;
        const score = {};
        for (const k in lexicon) score[k] = lexicon[k].reduce((n, w) => n + (count[w] ?? 0) * (weak.includes(w) ? 0.5 : 1), 0);
        return score;
    }
    function strongest(score: var, least: real): string {
        let best = "", most = least;
        for (const k in score) if (score[k] >= most) { best = k; most = score[k]; }
        return best;
    }
    // The song's mood: words per line over the whole song
    readonly property string songFeel: {
        if (!Lyrics.available) return "";
        const score = scoreOf(Lyrics.lines.map(l => l.text).join(" "));
        for (const k in score) score[k] /= Lyrics.lines.length;
        return strongest(score, 0.12);
    }
    readonly property string lineFeel: strongest(scoreOf(Lyrics.line), 1.5) // A line that clearly says it
    property string feeling: "enjoy" // chill, enjoy, fun, hype, sad, cry, love, angry, dreamy
    property string feelKind: "" // The iris it wears for the feeling ("" = the album's colour)
    property real feelSince: 0
    // Variety comes with the music, not dice: it changes every 32 beats (a phrase, about 15 s)
    readonly property int phrase: Math.floor(beats / 32)
    function wanted(): string {
        const words = lineFeel || songFeel, calmSong = vibeStyle === "chill", loud = vibeStyle === "hype";
        switch (words) {
        case "sad": return lineFeel === "sad" || (calmSong && phrase % 3 === 2) ? "cry" : "sad";
        case "love": return "love";
        case "joy": return loud ? "fun" : "enjoy";
        case "hype": return "hype";
        case "angry": return "angry";
        case "chill": return phrase % 3 === 2 ? "dreamy" : "chill";
        }
        return calmSong ? (phrase % 4 === 3 ? "dreamy" : "chill") : loud ? (phrase % 2 ? "fun" : "hype") : "enjoy";
    }
    Timer { // Feelings change slowly: each one holds a while, a lyric moment a little less
        interval: 1500
        repeat: true
        running: root.awake && root.mood === "vibe"
        triggeredOnStart: true
        onRunningChanged: if (!running) root.feelSince = 0 // Coming back, it feels the song again at once
        onTriggered: {
            const want = root.wanted();
            const hold = ["cry", "chill", "dreamy"].includes(root.feeling) ? 8000 : 5000;
            if (want === root.feeling || Date.now() - root.feelSince < hold) return;
            root.feeling = want;
            root.feelSince = Date.now();
            const kinds = ({ chill: ["byakugan", "", "rinnegan"], enjoy: ["", "sharingan", "sage"], fun: ["sage", "sharingan", "sunflower"], hype: ["sharingan", "mangekyo", "flame"], love: ["heart", "mangekyo"], angry: ["mangekyo", "rinneSharingan", "sharingan", "upperMoon"], dreamy: ["rinnegan", "byakugan", "galaxy"] })[want]; // Naruto eyes first
            root.feelKind = kinds ? kinds[root.phrase % kinds.length] : "";
        }
    }

    // What you are doing, from the focused window: it watches videos with you, reads code with you...
    // What it is looking at: the focused app, or the page in a browser, read from its id and title.
    // Each kind of thing has its own look; the eyes take the app's (or site's) colour unless the rule
    // names an iris. [scene, test, iris ("" = the app's colour), look [lid, slant, iris, size, lower lid, wet], gaze]
    // gaze: "scan" reads along lines, [x, y] holds a direction, "" glances about as usual
    readonly property var rules: [
        ["private", /password manager|bitwarden|1password|keepass|online banking|internet banking|paypal|log ?in to|sign ?in to|checkout|payment/, "normal", [0.8, -4, 1, 1, 0.3, 0], [-0.9, 0.6]], // Not looking, honest
        ["call", /zoom|google meet|meet\.google|jitsi|webex|huddle|in a call|video call/, "", [0.2, -5, 1, 1, 0.35, 0], [0.7, 0.3]], // Shy on camera
        ["anime", /crunchyroll|hianime|aniwatch|9anime|myanimelist|anilist|anime/, "sharingan", [0, -7, 1.12, 1.08, 0.2, 0.15], [0, 0.3]],
        ["video", /youtube|netflix|twitch|prime video|disney\+|hulu|stremio|mpv|vlc|celluloid|haruna|plex|jellyfin/, "", [0, -6, 1.12, 1.08, 0, 0.2], [0, 0.35]], // Hooked, glossy
        ["music", /spotify|soundcloud|youtube music|tidal|deezer|rhythmbox|amberol/, "", [0.3, -4, 1, 1, 0.5, 0], ""], // Smiling
        ["game", /steam_app|lutris|heroic|minecraft|gamescope|retroarch|bottles|itch/, "mangekyo", [0.26, 8, 0.95, 1, 0, 0], [0, 0]], // Locked in
        ["ai", /claude|chatgpt|openai|gemini|copilot|perplexity|deepseek|mistral|grok/, "rinnegan", [0, -6, 1.08, 1.06, 0.15, 0], ""], // Curious
        ["code", /^code|cursor|zed|jetbrains|idea|pycharm|webstorm|neovide|android-studio|github|gitlab|stack overflow|codepen|leetcode/, "sharingan", [0.2, 4, 0.95, 1, 0, 0], "scan"],
        ["terminal", /kitty|foot|alacritty|wezterm|ghostty|konsole|terminal|tmux/, "mangekyo", [0.24, 6, 0.95, 1, 0, 0], "scan"], // Hacker squint
        ["chat", /discord|vesktop|telegram|whatsapp|signal|slack|element|messenger|teams|matrix/, "", [0.12, -4, 1.04, 1.02, 0.35, 0], [0, 0.35]], // Friendly, reading messages
        ["mail", /gmail|outlook|thunderbird|evolution|geary|proton ?mail|inbox/, "", [0.22, 2, 0.98, 1, 0.1, 0], "scan"],
        ["feed", /instagram|\/ x\b|twitter|reddit|tiktok|facebook|threads|pinterest|tumblr|bluesky|mastodon|9gag/, "", [0, -6, 1.1, 1.06, 0.25, 0.1], [0, 0.55]], // Scrolling, wide-eyed
        ["shopping", /amazon|ebay|aliexpress|temu|shein|etsy|jumia|shop|cart|store/, "star", [0, -7, 1.1, 1.08, 0.3, 0], ""], // Wants it all
        ["reading", /pdf|okular|zathura|evince|papers|docs\.google|google docs|notion|obsidian|wikipedia|medium|substack|readme|writer|kindle|calibre|foliate/, "byakugan", [0.22, 0, 0.96, 1, 0.1, 0], "scan"],
        ["planning", /calendar|sheets|excel|calc|jira|linear|trello|asana|monday|clickup|todo|tasks/, "sage", [0.24, 5, 0.94, 1, 0, 0], ""], // Busy, on the clock
        ["design", /figma|gimp|krita|inkscape|blender|photoshop|canva|aseprite|darktable|penpot|kdenlive|davinci/, "byakugan", [0, -6, 1.08, 1.06, 0.2, 0], ""], // Admiring
        ["photos", /photos|gwenview|loupe|eog|imv|shotwell|gallery|instagram/, "heart", [0.1, -5, 1.05, 1.04, 0.4, 0], ""],
        ["news", /news|bbc|cnn|al jazeera|aljazeera|reuters|guardian|nytimes/, "byakugan", [0.26, 3, 0.95, 1, 0, 0.1], "scan"],
        ["learning", /coursera|udemy|khan|duolingo|course|tutorial|lesson|lecture|docs\b|documentation/, "byakugan", [0.18, 2, 0.98, 1, 0.1, 0], "scan"],
        ["travel", /maps|google earth|booking|airbnb|weather|flight|travel/, "rinnegan", [0.3, -6, 1, 1, 0.2, 0.2], [0.5, -0.5]], // Dreaming of going
        ["files", /dolphin|nautilus|thunar|nemo|pcmanfm|files|yazi|ranger/, "", [0.1, 0, 1, 1, 0, 0], ""],
        ["system", /settings|control center|btop|htop|system ?monitor|resources|pavucontrol|nm-connection/, "rinneSharingan", [0.3, 6, 0.9, 1, 0, 0], ""]
    ]
    readonly property var sceneRule: {
        const w = ToplevelManager.activeToplevel;
        if (!w) return null;
        const subject = `${(w.appId ?? "").toLowerCase()} ${(w.title ?? "").toLowerCase()}`;
        return rules.find(rule => rule[1].test(subject)) ?? ["", null, "", [0.06, 0, 1, 1, 0.1, 0], ""];
    }
    readonly property string scene: sceneRule?.[0] ?? ""
    readonly property string sceneKind: sceneRule ? (sceneRule[2] || "album") : "normal" // "album" in the app's colour
    readonly property var sceneLook: sceneRule?.[3] ?? [0.04, 0, 1, 1]
    readonly property var sceneGaze: sceneRule?.[4] ?? ""
    readonly property bool sceneScan: sceneGaze === "scan"
    // Things happening on the page: a new message (a number in the title goes up) makes it look wide,
    // anything else changing (a new tab, a new chat) earns a curious blink
    readonly property string pageTitle: ToplevelManager.activeToplevel?.title ?? ""
    property string lastApp: ""
    // Real pupils: wider with interest, love and excitement, narrower with focus and anger, wider in
    // the dark (evenings, videos, games), snapping small when the eye opens to light, never quite still
    property bool night: false
    Timer { interval: 60000; running: true; repeat: true; triggeredOnStart: true; onTriggered: { const h = new Date().getHours(); root.night = h >= 20 || h < 6; } }
    readonly property real pupilMood: ({ love: 1.6, ask: 1.45, done: 1.4, listen: 1.25, shy: 1.15, think: 0.9, work: 0.65, error: 0.55 })[mood]
        ?? (mood === "vibe" ? ({ love: 1.65, hype: 1.5, fun: 1.4, dreamy: 1.35, enjoy: 1.3, sad: 1.15, chill: 1.1, cry: 1, angry: 0.55 })[feeling] ?? 1.1 : 1)
    readonly property real pupilLight: (["video", "anime", "game", "music"].includes(scene) ? 1.25 : ["code", "terminal", "reading", "mail", "news", "learning"].includes(scene) ? 0.8 : 1) * (night ? 1.2 : 1)
    property real hippus: 1 // Pupil unrest: a slow, constant drift in size
    Behavior on hippus { NumberAnimation { duration: 1600; easing.type: Easing.InOutSine } }
    property real lightKick: 1 // The light reflex
    property real microX: 0 // Microsaccades: tiny jumps while fixating
    property real microY: 0
    readonly property real pupilSize: Math.max(0.45, Math.min(1.8, pupilMood * pupilLight * (quirk === "wide" ? 1.5 : watching || curious ? 1.3 : 1))) * hippus * lightKick
    SequentialAnimation {
        id: lightReflex
        NumberAnimation { target: root; property: "lightKick"; to: 0.6; duration: 200; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "lightKick"; to: 1; duration: 1300; easing.type: Easing.InOutSine }
    }
    onAwakeChanged: if (awake) lightReflex.restart()
    Timer {
        running: root.awake
        repeat: true
        interval: 900
        onTriggered: {
            interval = 600 + Math.random() * 1400;
            root.microX = (Math.random() - 0.5) * 1.6;
            root.microY = (Math.random() - 0.5) * 1.0;
            if (Math.random() < 0.6) root.hippus = 0.9 + Math.random() * 0.2;
        }
    }
    // The music pet glances at each new page for a few seconds, then goes back to the song.
    // On a private page it keeps looking away for as long as you stay there
    property bool peeking: false
    Timer { id: peekEnd; interval: 6000; onTriggered: root.peeking = false }
    readonly property bool onPage: calm && mood === "vibe" && sceneRule !== null && (peeking || scene === "private")
    property int lastCount: 0
    onPageTitleChanged: {
        const app = ToplevelManager.activeToplevel?.appId ?? "", count = parseInt((pageTitle.match(/\((\d+)\)|(\d+) unread/) ?? [])[1] ?? (pageTitle.match(/(\d+) unread/) ?? [])[1] ?? "0");
        if (idle && awake && app === lastApp && quirk === "") {
            if (count > lastCount) react("wide", 1200);
            else blink.restart();
        }
        if (calm && awake && mood === "vibe") {
            if (app === lastApp && count > lastCount) react("wide", 1200);
            peeking = true;
            peekEnd.restart();
        }
        if (app !== lastApp && awake) lightReflex.restart(); // A new window: new light
        lastApp = app;
        lastCount = count;
    }
    // Where the eyes point, -1 to 1: at the pointer when it is over the face, else wherever the mood says
    readonly property bool watching: petting.hovered
    // The eyes always follow the cursor, wherever it is on screen. Hyprland's socket is asked
    // for it directly: starting hyprctl this often would stall the shell
    property point cursor: Qt.point(-1, -1)
    property point centre: Qt.point(0, 0) // The face, in screen coordinates
    property bool moving: false // The cursor moved just now: only then do the eyes follow it
    readonly property bool tracking: moving && cursor.x >= 0 && !sleepy
    // How the cursor is being moved, for its reactions: shaken about makes it dizzy (@_@),
    // a sudden dash after stillness startles it, long stillness bores it
    property real travel: 0
    property int still: 0
    Timer {
        id: stopped
        interval: 1200
        onTriggered: root.moving = false
    }
    function felt(x: real, y: real) {
        const d = cursor.x < 0 ? 0 : Math.hypot(x - cursor.x, y - cursor.y);
        travel = travel * 0.95 + d;
        if (d > 2) {
            moving = true;
            stopped.restart();
            if (quirk === "bored") quirk = "";
            if (d > 160 && still > 60 && quirk === "" && idle) react("wide", 1100); // Startled
            still = 0;
        } else if (++still > 400 && idle && quirk === "") {
            quirk = "bored"; // 20 s without the cursor moving
        }
        if (travel > 7000 && quirk !== "dizzy" && !calm && (idle || mood === "work" || mood === "think")) {
            travel = 0;
            react("dizzy", 2800);
        }
    }
    function react(what: string, ms: int) {
        quirk = what;
        unquirk.interval = ms;
        unquirk.restart();
    }
    readonly property real aimX: tracking && !(mood === "shy") ? Math.max(-1, Math.min(1, (cursor.x - centre.x) / 380)) : mood === "shy" ? look * 0.6 : mood === "think" ? 0.55 : mood === "work" || ((idle || onPage) && sceneScan) ? scan * 0.8 : (idle || onPage) && Array.isArray(sceneGaze) ? sceneGaze[0] : mood === "vibe" ? (feeling === "dreamy" ? 0.55 : danceLook) : look
    readonly property real aimY: tracking && !(mood === "shy") ? Math.max(-1, Math.min(1, (cursor.y - centre.y) / 320)) : mood === "shy" ? 0.9 : mood === "think" ? -0.35 : sleepy ? 0.3 : (idle || onPage) && Array.isArray(sceneGaze) ? sceneGaze[1] : (idle || onPage) && sceneScan ? 0.15 : mood === "vibe" ? ({ sad: 0.45, cry: 0.5, dreamy: -0.55 })[feeling] ?? 0 : 0
    Socket {
        id: hypr
        path: `${Quickshell.env("XDG_RUNTIME_DIR")}/hypr/${Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")}/.socket.sock`
        onConnectedChanged: if (connected) {
            write("j/cursorpos");
            flush();
        }
        parser: SplitParser {
            splitMarker: "}"
            onRead: data => {
                const x = /"x":\s*(-?\d+)/.exec(data), y = /"y":\s*(-?\d+)/.exec(data);
                if (!x || !y) return;
                // The windows holding a face are centred on their screen
                const here = root.mapToItem(null, root.width / 2, root.height / 2);
                root.centre = Qt.point(root.Screen.virtualX + (root.Screen.width - (root.Window.width || root.Screen.width)) / 2 + here.x, root.Screen.virtualY + here.y);
                root.felt(+x[1], +y[1]);
                root.cursor = Qt.point(+x[1], +y[1]);
            }
        }
    }
    Timer { // Hyprland answers once and hangs up, so each look is a fresh connection
        interval: 50
        repeat: true
        running: root.awake
        onTriggered: {
            hypr.connected = false;
            hypr.connected = true;
        }
    }
    property real scan: 0
    clip: !big

    // Which eye it wears: each mood has its own, and idle it changes now and then
    // "a|b" gives each eye its own, screen-left first. At rest the eyes are normal; now and then one
    // activates on its own (one normal, one Sharingan), both do, or each turns to a different one,
    // and after a few seconds they settle back
    readonly property var powers: ["sharingan", "mangekyo", "rinneSharingan", "rinnegan", "sage", "byakugan", "star", "galaxy", "cat", "crystal", "sixEyes", "ringed", "heart", "clock", "upperMoon", "geass", "sunflower", "flame"]
    property string idleKind: "normal"
    function pick(): string {
        const naruto = ["sharingan", "mangekyo", "rinnegan", "rinneSharingan", "byakugan", "sage"];
        const any = () => Math.random() < 0.75 ? naruto[Math.floor(Math.random() * naruto.length)] : powers[Math.floor(Math.random() * powers.length)]; // Mostly Naruto
        const r = Math.random();
        if (r < 0.45) return Math.random() < 0.5 ? `normal|${any()}` : `${any()}|normal`;
        if (r < 0.8) return any();
        return `${any()}|${any()}`;
    }
    readonly property string kind: quirk === "dizzy" ? "spiral" : quirk === "drop" ? "star" : ({
        work: "sharingan", // Spins while it works
        think: "rinnegan",
        ask: "mangekyo|rinnegan",
        listen: "byakugan", // Sees everything you say
        done: "sage", // Calm, golden: the job is done
        love: "mangekyo",
        error: "rinneSharingan"
        // vibe: whatever it has transformed into, else its usual eyes
    })[mood] ?? (idleKind !== "normal" ? idleKind : idle || onPage ? sceneKind : mood === "vibe" ? (feelKind || "album") : "normal")

    // The expression, from the mood: [upper lid 0-1, lid slant (deg, + = angry), iris size, eye size]
    // and a face for the closed-eye ones: happy ^ ^, squeeze > <, sleep —
    readonly property string face: "open" // Closed-eye glyphs (^ ^, > <) are gone: lids close for real
    readonly property var expression: sleepy ? [0.55, 0, 1, 0.96] : ({
        // Password: eyes shut... mostly. Now and then it peeks at what you type, and snaps shut again
        shy: quirk === "peek" ? [0.62, -4, 1, 1] : [1, 0, 1, 1],
        // vibe: [upper lid, slant, iris, size, lower lid raised (smiling eyes), wet (tears)]
        vibe: quirk === "wide" ? [0, -8, 0.85, 1.12] : onPage ? sceneLook : quirk === "drop" ? [0, -10, 1.15, 1.12] : quirk === "feel" ? [1, -4, 1, 1, feeling === "sad" ? 0.1 : 0.62, 0] : ({
            chill: [0.45, -3, 1, 1, 0.2, 0], // Heavy, peaceful lids
            enjoy: [0.16, -3, 1.04, 1.02, 0.66, 0], // Smiling eyes: the lower lids rise
            fun: [0.03, -5, 1.1, 1.05, 0.32, 0], // Bright, sparkling
            hype: [0.02, 7, 1, 1.06, 0, 0], // Fired up, wide and fierce
            sad: [0.36, -14, 1.06, 1, 0.12, 0.7], // Inner corners up, glossy, looking down
            cry: [0.58, -18, 1, 0.98, 0.45, 1], // Squeezed, tears falling
            love: [0.1, -4, 1.06, 1.04, 0.38, 0.25], // Heart eyes and a blush
            angry: [0.42, 16, 0.72, 1, 0.05, 0], // Narrowed, small pupils
            dreamy: [0.42, -7, 1, 1, 0.22, 0.3] // Gazing up and away
        })[feeling] ?? [0.26, -5, 1, 1.02],
        done: [0, -6, 1.1, 1.08], // Bright and wide
        love: [0, -6, 1.12, 1.1],
        work: [0.3, 9, 0.92, 1], // Focused: narrowed, a little fierce
        think: [0.18, -4, 0.95, 1], // Looking up and aside, mildly puzzled
        ask: [0, -8, 1.12, 1.14], // Wide open: it needs you
        listen: [0, -5, 1.05, 1.06],
        error: [0.36, 14, 0.7, 1] // Angry: slanted lids, pupils shrunk
    })[mood] ?? (quirk === "dizzy" ? [0.16, -6, 1, 1.03] : quirk === "bored" ? [0.5, -2, 0.95, 1] : quirk === "wide" ? [0, -8, 0.85, 1.12] : quirk === "squint" ? [0.42, 4, 0.95, 1] : watching || curious ? [0, -6, 1.08, 1.08] : sceneLook)

    Timer { // Glances, blinks and the odd idle expression
        interval: 2600
        repeat: true
        running: root.awake
        onTriggered: {
            interval = 1800 + Math.random() * 3200;
            if (Math.random() < 0.45) root.look = Math.round(Math.random() * 2 - 1);
            if (root.quirk !== "dizzy") blink.restart();
            if (root.idle && !root.watching && root.quirk === "" && Math.random() < 0.18)
                root.react(["wink", "squint", "wide"][Math.floor(Math.random() * 3)], 1400);
            if (root.mood === "vibe" && root.quirk === "") { // Closes its eyes to feel it, or winks when it is having fun
                const feel = ({ chill: 0.5, enjoy: 0.3, love: 0.25, sad: 0.15, dreamy: 0.3 })[root.feeling] ?? 0;
                const wink = ({ fun: 0.25, hype: 0.06, enjoy: 0.08, love: 0.1 })[root.feeling] ?? 0;
                const roll = Math.random();
                if (roll < feel) root.react("feel", ["chill", "dreamy"].includes(root.feeling) ? 2800 : 1800);
                else if (roll < feel + wink) root.react("wink", 1100);
            }
        }
    }
    Timer { // Password: sneaks a peek, one eye or both, then shuts them fast
        interval: 1800
        repeat: true
        running: root.awake && root.mood === "shy"
        onTriggered: {
            interval = 1300 + Math.random() * 2600;
            if (root.quirk !== "") return;
            root.look = Math.round(Math.random() * 2 - 1);
            root.react(Math.random() < 0.55 ? "peekOne" : "peek", 450 + Math.random() * 500);
        }
    }
    Timer {
        id: unquirk
        interval: 1400
        onTriggered: root.quirk = ""
    }
    Timer { // Idle: transforms now and then, then settles back to normal
        interval: 9000
        repeat: true
        running: root.awake && (root.idle || (root.mood === "vibe" && !root.calm)) // The pet keeps its album eyes
        onTriggered: {
            const transformed = root.idleKind !== "normal";
            root.idleKind = transformed ? (Math.random() < 0.75 ? "normal" : root.pick()) : root.pick();
            interval = root.idleKind === "normal" ? 7000 + Math.random() * 12000 : 4000 + Math.random() * 7000;
        }
        onRunningChanged: if (!running) root.idleKind = "normal"
    }
    SequentialAnimation on scan { // Reading while it works
        running: root.awake && (root.mood === "work" || ((root.idle || root.onPage) && root.sceneScan))
        loops: Animation.Infinite
        NumberAnimation { to: 1; duration: root.calm ? 2400 : 900; easing.type: Easing.InOutSine }
        NumberAnimation { to: -1; duration: root.calm ? 2400 : 900; easing.type: Easing.InOutSine }
    }

    // Tomoe click round a third of a turn now and then; while it works they spin
    property real spin: 0
    Timer {
        interval: 5000
        repeat: true
        running: root.awake && root.mood !== "work" && /haringan|mangekyo/.test(root.kind)
        onTriggered: {
            interval = 3500 + Math.random() * 5000;
            turning.to = root.spin + 120;
            turning.restart();
        }
    }
    NumberAnimation {
        id: turning
        target: root
        property: "spin"
        duration: 650
        easing.type: Easing.OutBack
        easing.overshoot: 1.6
    }
    NumberAnimation on spin {
        running: root.awake && (root.mood === "work" || root.quirk === "dizzy")
        loops: Animation.Infinite
        from: root.spin
        to: root.spin + 360
        duration: root.calm ? 4500 : 1300
    }
    HoverHandler { // Back and forth a few times is a pet
        id: petting
        property real lastX: 0
        property int direction: 0
        property int turns: 0
        onPointChanged: {
            const x = point.position.x, d = Math.sign(x - lastX);
            if (Math.abs(x - lastX) < 3) return;
            if (d !== direction) {
                direction = d;
                turns++;
                settle.restart();
                if (turns >= 5) {
                    turns = 0;
                    Buddy.pet();
                }
            }
            lastX = x;
        }
    }
    Timer {
        id: settle
        interval: 700
        onTriggered: petting.turns = 0
    }

    Item { // Moves as a whole: hops, shakes, pops
        id: body
        property real hop: 0
        property real shake: 0
        property real pop: 1
        width: face.width
        height: face.height
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: shake
        // No bouncing up and down (it hit the edges): the beat is a pulse instead. The heavy lash
        // line makes the eyes look high, so they sit a touch lower
        anchors.verticalCenterOffset: hop + (root.mood === "vibe" ? root.unit : 0)
        QtObject {
            id: breath
            property real level: 0
            SequentialAnimation on level {
                running: root.awake
                loops: Animation.Infinite
                NumberAnimation { to: 1; duration: root.sleepy ? 2600 : 1700; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0; duration: root.sleepy ? 2600 : 1700; easing.type: Easing.InOutSine }
            }
        }
        SequentialAnimation { // A new mood arrives with a bounce
            id: popping
            NumberAnimation { target: body; property: "pop"; to: 1.18; duration: 110; easing.type: Easing.OutQuad }
            NumberAnimation { target: body; property: "pop"; to: 1; duration: 460; easing.type: Easing.OutBack; easing.overshoot: 3 }
        }
        SequentialAnimation { // Happy hops when done
            id: hopping
            loops: 2
            NumberAnimation { target: body; property: "hop"; to: -4 * root.unit; duration: 140; easing.type: Easing.OutQuad }
            NumberAnimation { target: body; property: "hop"; to: 0; duration: 170; easing.type: Easing.InQuad }
        }
        SequentialAnimation { // Shakes at an error
            id: shaking
            loops: 3
            NumberAnimation { target: body; property: "shake"; to: -3 * root.unit; duration: 45 }
            NumberAnimation { target: body; property: "shake"; to: 3 * root.unit; duration: 85 }
            NumberAnimation { target: body; property: "shake"; to: 0; duration: 45 }
        }
        Connections {
            target: root
            function onMoodChanged() {
                if (!root.awake || root.calm) return;
                popping.restart();
                if (root.mood === "done" || root.mood === "love") hopping.restart();
                if (root.mood === "error") shaking.restart();
            }
        }

        Row {
            id: face
            spacing: 12 * root.unit
            Item {
                id: head
                anchors.verticalCenter: parent.verticalCenter
                scale: body.pop * (1 + (root.calm ? 0.015 : 0.03) * breath.level)
                property real wobble: 0
                rotation: wobble
                SequentialAnimation on wobble {
                    running: root.quirk === "dizzy"
                    loops: Animation.Infinite
                    NumberAnimation { to: 9; duration: 260; easing.type: Easing.InOutSine }
                    NumberAnimation { to: -9; duration: 520; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 0; duration: 260; easing.type: Easing.InOutSine }
                    onRunningChanged: if (!running) head.wobble = 0
                }
                width: eyes.width
                height: eyes.height
                Row {
                    id: eyes
                    property real lid: 1 // Blinks close it
                    property double shutAt: 0
                    // Opening after a long close lets light in: the pupils snap small, then ease back
                    onLidChanged: if (lid < 0.05) shutAt = shutAt || Date.now(); else if (lid > 0.95 && shutAt) { if (Date.now() - shutAt > 200) lightReflex.restart(); shutAt = 0; }
                    spacing: (root.big ? 9 : 5) * root.unit
                    Repeater {
                        model: 2
                        Item { // One eye, drawn in a 110×60 box and scaled: all vector shapes, sharp at any size
                            id: eye
                            required property int index
                            readonly property real facing: index === 0 ? -1 : 1
                            readonly property bool winking: root.quirk === "wink" && index === 1
                            // Thinking: one eye narrower than the other
                            readonly property var shape: winking || (root.quirk === "peekOne" && root.mood === "shy" && index === 0) ? [1, 0, 1, 1] : root.quirk === "peekOne" && root.mood === "shy" ? [0.6, -4, 1, 1] : root.mood === "think" && index === 0 ? [0.36, -10, 0.95, 0.97] : root.expression
                            property real cover: shape[0]
                            property real slant: shape[1]
                            property real irisSize: shape[2]
                            property real size: shape[3]
                            property real lower: shape[4] ?? 0 // Lower lid raised: smiling or squeezed eyes
                            property real wet: shape[5] ?? 0 // Glossy, then tears
                            Behavior on lower { NumberAnimation { duration: 450; easing.type: Easing.InOutSine } }
                            Behavior on wet { NumberAnimation { duration: 1200; easing.type: Easing.InOutSine } } // Tears well up slowly
                            readonly property bool sparkly: root.mood === "vibe" && ["fun", "love", "enjoy", "hype"].includes(root.feeling)
                            // 1 open, 0 shown as a closed-eye glyph (^, >, —)
                            property real open: root.face === "open" ? 1 : 0
                            Behavior on cover { SpringAnimation { spring: 6; damping: 0.42; epsilon: 0.005 } }
                            Behavior on slant { SpringAnimation { spring: 6; damping: 0.42; epsilon: 0.1 } }
                            Behavior on irisSize { SpringAnimation { spring: 6; damping: 0.35; epsilon: 0.005 } }
                            Behavior on size { SpringAnimation { spring: 6; damping: 0.35; epsilon: 0.005 } }
                            Behavior on open { NumberAnimation { duration: 240; easing.type: Easing.InOutQuad } }
                            readonly property real s: 50 * root.unit * size / 110
                            width: 50 * root.unit * 1.1
                            height: 60 * 50 * root.unit * 1.1 / 110
                            readonly property string opening: "M 6 40 C 18 12 66 2 96 22 C 86 48 40 60 6 40 Z"
                            readonly property color ink: Qt.lighter(pupil.glow, 1.3)
                            // The lid edge: the upper curve when open, the lower one when shut, in between as it closes
                            readonly property var upper: [[6, 40], [18, 12], [66, 2], [96, 22]]
                            readonly property var shut: [[6, 40], [40, 60 - 60 * lower], [86, 48 - 55 * lower], [96, 22]] // Closed over a raised lower lid: a happy arc
                            function lowY(k: real, i: int): real { // The lower lid's control points, meeting the shut lid when closed
                                const open = i === 0 ? 61 - 26 * lower : 49 - 20 * lower, closed = shut[i + 1][1] + 1;
                                return open + (closed - open) * k * k;
                            }
                            function edge(k: real): var {
                                const e = k * k * (3 - 2 * k); // Eased, so the lid speeds up then lands
                                return upper.map((p, i) => [p[0] + (shut[i][0] - p[0]) * e, p[1] + (shut[i][1] - p[1]) * e]);
                            }
                            function at(c: var, t: real): var {
                                const u = 1 - t;
                                const f = (i) => u * u * u * c[0][i] + 3 * u * u * t * c[1][i] + 3 * u * t * t * c[2][i] + t * t * t * c[3][i];
                                const d = (i) => 3 * u * u * (c[1][i] - c[0][i]) + 6 * u * t * (c[2][i] - c[1][i]) + 3 * t * t * (c[3][i] - c[2][i]);
                                const dx = d(0), dy = d(1), n = Math.hypot(dx, dy) || 1;
                                return { x: f(0), y: f(1), tx: dx / n, ty: dy / n };
                            }
                            function lidLine(k: real, drop: real): string {
                                const c = edge(k);
                                return `M ${c[0][0]} ${c[0][1] + drop} C ${c[1][0]} ${c[1][1] + drop} ${c[2][0]} ${c[2][1] + drop} ${c[3][0]} ${c[3][1] + drop}`;
                            }
                            function lidFill(k: real): string {
                                const c = edge(k);
                                return `M -12 -12 L 122 -12 L 122 ${c[3][1]} L ${c[3][0]} ${c[3][1]} C ${c[2][0]} ${c[2][1]} ${c[1][0]} ${c[1][1]} ${c[0][0]} ${c[0][1]} L -12 ${c[0][1]} Z`;
                            }
                            function strand(c: var, t: real, length: real, up: real): string {
                                const p = at(c, t), nx = p.ty, ny = -p.tx, w = 1.5;
                                const L = length * up;
                                const tip = [p.x + nx * L + p.tx * Math.abs(L) * 0.6, p.y + ny * L + p.ty * Math.abs(L) * 0.6];
                                const mid = [p.x + nx * L * 0.7 + p.tx * Math.abs(L) * 0.1, p.y + ny * L * 0.7 + p.ty * Math.abs(L) * 0.1];
                                return `M ${p.x - p.tx * w} ${p.y - p.ty * w} Q ${mid[0] - p.tx * w * 0.4} ${mid[1] - p.ty * w * 0.4} ${tip[0]} ${tip[1]} Q ${mid[0] + p.tx * w * 0.4} ${mid[1] + p.ty * w * 0.4} ${p.x + p.tx * w} ${p.y + p.ty * w} Z `;
                            }
                            function lashes(k: real): string {
                                const c = edge(k), up = 1 - 2 * Math.min(1, k * 1.15); // Up when open, down when shut
                                if (Math.abs(up) < 0.12) return "";
                                // Clumped and spiky like drawn lashes: short ones inside, long sweeping ones outside
                                const set = [[0.2, 3], [0.3, 5], [0.37, 3.5], [0.46, 6.5], [0.54, 5], [0.62, 8.5], [0.69, 7], [0.76, 11], [0.82, 9.5], [0.88, 14], [0.93, 12], [0.975, 16]];
                                return set.map(([t, l]) => strand(c, t, l, up)).join("");
                            }
                            function lashBand(k: real): string {
                                const c = edge(k), n = 18, top = [], bottom = [];
                                for (let i = 0; i <= n; i++) {
                                    const t = i / n, p = at(c, t);
                                    const thick = 1.2 + 5.2 * Math.sin(Math.PI * Math.min(1, t * 1.15)) + (t > 0.85 ? (t - 0.85) * 22 : 0);
                                    bottom.push(`${p.x.toFixed(2)} ${(p.y + 1).toFixed(2)}`);
                                    top.push(`${(p.x + p.ty * thick).toFixed(2)} ${(p.y - p.tx * thick).toFixed(2)}`);
                                }
                                const wing = at(c, 1); // The wing flicks out past the corner
                                return `M ${bottom.join(" L ")} L ${(wing.x + 9).toFixed(2)} ${(wing.y - 7).toFixed(2)} L ${top.reverse().join(" L ")} Z`;
                            }
                            readonly property string lowerLashes: {
                                const c = [[96, 22], [86, 48], [40, 60], [6, 40]];
                                return [0.12, 0.22, 0.32].map(t => strand(c, t, 4.5 - t * 6, 1)).join("");
                            }
                            // Each eye transforms on its own, the way it does in the anime: a quick turn,
                            // and it changes as it spins. The second eye follows a beat later
                            readonly property string want: root.kind.split("|")[index] ?? root.kind
                            property string shown: want
                            property real morph: 1
                            property real morphTurn: 0
                            onWantChanged: if (root.awake && want !== shown) changing.restart(); else shown = want
                            SequentialAnimation {
                                id: changing
                                PauseAnimation { duration: eye.index * 140 }
                                ParallelAnimation {
                                    NumberAnimation { target: eye; property: "morph"; to: 0.35; duration: 170; easing.type: Easing.InQuad }
                                    NumberAnimation { target: eye; property: "morphTurn"; from: 0; to: 180; duration: 170; easing.type: Easing.InQuad }
                                }
                                ScriptAction { script: eye.shown = eye.want }
                                ParallelAnimation {
                                    NumberAnimation { target: eye; property: "morph"; to: 1; duration: 420; easing.type: Easing.OutBack; easing.overshoot: 2 }
                                    NumberAnimation { target: eye; property: "morphTurn"; to: 360; duration: 420; easing.type: Easing.OutCubic }
                                }
                                ScriptAction { script: eye.morphTurn = 0 }
                            }

                            RectangularShadow { // Glow in the iris's colour
                                visible: root.big
                                anchors.centerIn: parent
                                width: parent.width * 0.8
                                height: parent.height * 0.6 * Math.max(0.1, (1 - eye.cover) * eye.open)
                                radius: height / 2
                                blur: 8 * root.unit
                                color: Qt.alpha(pupil.glow, 0.55)
                            }
                            Item {
                                id: art
                                width: 110
                                height: 60
                                anchors.centerIn: parent
                                scale: eye.s
                                // The left eye is the right one mirrored
                                transform: Scale { origin.x: 55; xScale: eye.facing }
                                property real lookX: (root.aimX * 13 + root.microX) * eye.facing
                                property real lookY: root.aimY * 6 + root.microY
                                Behavior on lookX { SpringAnimation { spring: 5; damping: 0.38 } }
                                Behavior on lookY { SpringAnimation { spring: 5; damping: 0.38 } }

                                // How shut the lid is, 0 open to 1 closed: the expression, a blink, or closing
                                // before a closed-eye face (^ ^, > <) shows
                                readonly property real k: Math.min(1, Math.max(eye.cover, 1 - eyes.lid, 1 - eye.open))
                                Item { // The open eye: white, iris, highlights; the lid sweeps down over it
                                    anchors.fill: parent
                                    Shape { // White of the eye
                                        anchors.fill: parent
                                        preferredRendererType: Shape.CurveRenderer
                                        ShapePath {
                                            fillColor: "#F2F1F5"
                                            strokeColor: "transparent"
                                            PathSvg { path: eye.opening }
                                        }
                                    }
                                    NotchIris { // A tall oval, its top under the lid
                                        id: pupil
                                        kind: eye.shown
                                        dilate: root.pupilSize
                                        tint: root.mood === "vibe" && !root.onPage ? root.albumTint : AppColor.accent // Music: the album's colour; else the app's
                                        x: 51 - 25 + art.lookX
                                        y: 36 - 25 + art.lookY
                                        scale: 1.08 * eye.morph * eye.irisSize
                                        rotation: ((/haringan|mangekyo|spiral/.test(eye.shown) ? root.spin : 0) + eye.morphTurn) * eye.facing
                                        transform: Scale { origin.x: 25; origin.y: 25; yScale: 1.12 }
                                    }
                                    Item { // Highlights: fixed to the light, they don't spin with the iris
                                        x: art.lookX
                                        y: art.lookY
                                        Rectangle { x: 33; y: 16; width: 15; height: 10; radius: 5; rotation: -18; color: "#F6FFFFFF"; antialiasing: true } // The big shine
                                        Rectangle { x: 50; y: 20; width: 4; height: 4; radius: 2; color: "#E6FFFFFF"; antialiasing: true }
                                        NotchStar { x: 45; y: 22; width: 50; height: 50; scale: 0.36; points: 4; outer: 18; inner: 3; fill: "#DDFFFFFF" } // A sparkle low in the iris
                                        Item { // Happy eyes sparkle: a big twinkling star in the shine
                                            x: 16; y: -4; width: 50; height: 50
                                            opacity: eye.sparkly ? 1 : 0
                                            visible: opacity > 0.01
                                            Behavior on opacity { NumberAnimation { duration: 400 } }
                                            NotchStar { points: 4; outer: 18; inner: 2.6; fill: "#F2FFFFFF" }
                                            SequentialAnimation on scale {
                                                running: eye.sparkly && root.awake
                                                loops: Animation.Infinite
                                                NumberAnimation { from: 0.28; to: 0.46; duration: 700 + eye.index * 130; easing.type: Easing.InOutSine }
                                                NumberAnimation { to: 0.28; duration: 700 + eye.index * 130; easing.type: Easing.InOutSine }
                                            }
                                        }
                                        Rectangle { // Wet eyes: an extra trembling shine
                                            x: 26; y: 34; width: 9; height: 5; radius: 2.5; rotation: -12
                                            color: "#E6FFFFFF"
                                            antialiasing: true
                                            visible: eye.wet > 0.05
                                            opacity: eye.wet * shimmer.level
                                            QtObject {
                                                id: shimmer
                                                property real level: 1
                                                SequentialAnimation on level {
                                                    running: eye.wet > 0.05 && root.awake
                                                    loops: Animation.Infinite
                                                    NumberAnimation { to: 0.45; duration: 420; easing.type: Easing.InOutSine }
                                                    NumberAnimation { to: 1; duration: 420; easing.type: Easing.InOutSine }
                                                }
                                            }
                                        }
                                    }
                                    Shape { // The lower lid: rises into happy crescents, squeezes up when crying
                                        anchors.fill: parent
                                        visible: eye.lower > 0.01
                                        preferredRendererType: Shape.CurveRenderer
                                        ShapePath {
                                            fillColor: root.backdrop
                                            strokeColor: "transparent"
                                            // Up to the closed lid's line as the eye shuts, so a happy close leaves no gap
                                            PathSvg { path: `M 4 41 C 40 ${eye.lowY(art.k, 0)} 86 ${eye.lowY(art.k, 1)} 98 21 L 122 21 L 122 76 L -12 76 L -12 41 Z` }
                                        }
                                        ShapePath { // Its edge
                                            fillColor: "transparent"
                                            strokeColor: Qt.alpha(eye.ink, Math.min(0.6, eye.lower * 2))
                                            strokeWidth: 2.4
                                            capStyle: ShapePath.RoundCap
                                            PathSvg { path: `M 14 46 C 40 ${eye.lowY(art.k, 0) - 1} 80 ${eye.lowY(art.k, 1)} 90 31` }
                                        }
                                    }
                                    Shape { // Tears welling along the lower lid
                                        anchors.fill: parent
                                        opacity: eye.wet
                                        visible: opacity > 0.02
                                        preferredRendererType: Shape.CurveRenderer
                                        ShapePath {
                                            fillColor: "transparent"
                                            strokeColor: "#D9C7EBFF"
                                            strokeWidth: 3.2
                                            capStyle: ShapePath.RoundCap
                                            PathSvg { path: `M 18 ${46 - 14 * eye.lower} C 40 ${57 - 24 * eye.lower} 70 ${53 - 20 * eye.lower} 86 ${40 - 14 * eye.lower}` }
                                        }
                                    }
                                    Item { // The upper lid: its edge morphs from the open curve to the closed one
                                        anchors.fill: parent
                                        clip: true // It only ever covers this eye
                                        Item {
                                            anchors.fill: parent
                                            rotation: -eye.slant
                                            Shape {
                                                anchors.fill: parent
                                                preferredRendererType: Shape.CurveRenderer
                                                ShapePath { // Its shadow on the eye, just below the edge
                                                    fillColor: "transparent"
                                                    strokeColor: "#5C000000"
                                                    strokeWidth: 9
                                                    PathSvg { path: eye.lidLine(art.k, 4) }
                                                }
                                                ShapePath {
                                                    fillColor: root.backdrop
                                                    strokeColor: "transparent"
                                                    PathSvg { path: eye.lidFill(art.k) }
                                                }
                                            }
                                        }
                                    }
                                }
                                Shape { // Outside the opening, in the backdrop (keeps the iris inside the eye)
                                    anchors.fill: parent
                                    preferredRendererType: Shape.CurveRenderer
                                    ShapePath {
                                        fillColor: root.backdrop
                                        strokeColor: "transparent"
                                        fillRule: ShapePath.OddEvenFill
                                        PathSvg { path: "M -12 -12 L 122 -12 L 122 76 L -12 76 Z " + eye.opening }
                                    }
                                }
                                Shape { // Lid edge and real lashes: tapered strands, longer towards the outer corner,
                                    // curling up and out; as the lid closes they turn down, like closed anime eyes
                                    anchors.fill: parent
                                    rotation: -eye.slant
                                    opacity: eye.open > 0.02 || art.k < 1 ? 1 : 0
                                    preferredRendererType: Shape.CurveRenderer
                                    ShapePath { // The lash line: a heavy band, thickest in the middle, winged at the corner
                                        fillColor: eye.ink
                                        strokeColor: "transparent"
                                        PathSvg { path: eye.lashBand(art.k) }
                                    }
                                    ShapePath {
                                        fillColor: eye.ink
                                        strokeColor: "transparent"
                                        PathSvg { path: eye.lashes(art.k) }
                                    }
                                }
                                Shape { // The crease: a faint fold above the lid
                                    anchors.fill: parent
                                    rotation: -eye.slant
                                    opacity: 0.35 * (1 - art.k * 0.6)
                                    preferredRendererType: Shape.CurveRenderer
                                    ShapePath {
                                        fillColor: "transparent"
                                        strokeColor: eye.ink
                                        strokeWidth: 1.6
                                        capStyle: ShapePath.RoundCap
                                        PathSvg { path: "M 22 14 C 40 -2 74 -4 96 8" }
                                    }
                                }
                                Rectangle { // Tear duct at the inner corner
                                    x: 4
                                    y: 36.5
                                    width: 8
                                    height: 6
                                    radius: 3
                                    color: "#E8A0AE"
                                    opacity: 0.85 * (1 - art.k)
                                    antialiasing: true
                                }
                                Shape { // Lower lashes: a few short ones at the outer half
                                    anchors.fill: parent
                                    anchors.topMargin: -eye.lower * 14
                                    anchors.bottomMargin: eye.lower * 14
                                    opacity: (1 - art.k) * 0.85
                                    preferredRendererType: Shape.CurveRenderer
                                    ShapePath {
                                        fillColor: Qt.alpha(eye.ink, 0.8)
                                        strokeColor: "transparent"
                                        PathSvg { path: eye.lowerLashes }
                                    }
                                    ShapePath {
                                        fillColor: "transparent"
                                        strokeColor: "#73FFFFFF"
                                        strokeWidth: 2
                                        capStyle: ShapePath.RoundCap
                                        PathSvg { path: "M 36 54 C 54 57 72 51 86 40" }
                                    }
                                }
                                Shape { // Closed-eye glyph: ^ happy (and the wink), > squeezed shut
                                    anchors.fill: parent
                                    opacity: Math.max(0, 1 - eye.open * 2.5) // After the lid has come down
                                    scale: 0.7 + 0.3 * (1 - eye.open)
                                    preferredRendererType: Shape.CurveRenderer
                                    ShapePath {
                                        fillColor: "transparent"
                                        strokeColor: eye.ink
                                        strokeWidth: 10
                                        capStyle: ShapePath.RoundCap
                                        joinStyle: ShapePath.RoundJoin
                                        PathSvg { path: root.face === "squeeze" ? "M 84 16 L 26 32 L 84 48" : "M 14 46 C 30 10 80 10 96 46" }
                                    }
                                }
                                Repeater { // Crying: tears roll down from under the eye, one after another
                                    model: 2
                                    Rectangle {
                                        id: tear
                                        required property int index
                                        x: 26 + index * 18
                                        width: 11
                                        height: 15
                                        radius: 5.5
                                        color: "#CCB4E0FF"
                                        antialiasing: true
                                        opacity: 0
                                        Rectangle { x: 2.5; y: 3; width: 3.4; height: 4.5; radius: 1.7; color: "#F2FFFFFF" } // Its shine
                                        SequentialAnimation {
                                            running: eye.wet > 0.9 && root.awake
                                            loops: Animation.Infinite
                                            onRunningChanged: if (!running) tear.opacity = 0
                                            PauseAnimation { duration: 500 + tear.index * 900 + eye.index * 350 }
                                            ParallelAnimation {
                                                NumberAnimation { target: tear; property: "y"; from: 46; to: 64; duration: 1400; easing.type: Easing.InQuad }
                                                NumberAnimation { target: tear; property: "height"; from: 9; to: 16; duration: 1400 }
                                                SequentialAnimation {
                                                    NumberAnimation { target: tear; property: "opacity"; from: 0; to: 1; duration: 350 }
                                                    PauseAnimation { duration: 600 }
                                                    NumberAnimation { target: tear; property: "opacity"; to: 0; duration: 450 }
                                                }
                                            }
                                        }
                                    }
                                }
                                Rectangle { // Blush when it is happy
                                    x: 52
                                    y: 50
                                    width: 46
                                    height: 13
                                    radius: 6.5
                                    color: "#FF7A9A"
                                    opacity: root.face === "happy" ? 0.6 : 0
                                    antialiasing: true
                                    Behavior on opacity { NumberAnimation { duration: 250 } }
                                }
                            }
                        }
                    }
                    SequentialAnimation {
                        id: blink
                        readonly property bool heavy: root.sleepy || root.quirk === "bored" || (root.mood === "vibe" && ["sad", "cry", "chill", "dreamy"].includes(root.feeling))
                        property bool twice: false
                        ScriptAction { script: blink.twice = !blink.heavy && Math.random() < 0.22 }
                        NumberAnimation { target: eyes; property: "lid"; to: 0; duration: blink.heavy ? 260 : 75; easing.type: Easing.InQuad }
                        PauseAnimation { duration: blink.heavy ? 220 : 35 }
                        NumberAnimation { target: eyes; property: "lid"; to: 1; duration: blink.heavy ? 420 : 190; easing.type: Easing.OutCubic }
                        SequentialAnimation { // Now and then a quick second blink
                            loops: blink.twice ? 1 : 0
                            PauseAnimation { duration: 90 }
                            NumberAnimation { target: eyes; property: "lid"; to: 0; duration: 70; easing.type: Easing.InQuad }
                            NumberAnimation { target: eyes; property: "lid"; to: 1; duration: 180; easing.type: Easing.OutCubic }
                        }
                    }
                }
            }
            StyledText {
                visible: root.labelled
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, root.width - eyes.width - side.width - 60)
                elide: Text.ElideRight
                text: Buddy.text
                font.pixelSize: Appearance.font.pixelSize.small
                font.weight: Font.DemiBold
                color: Appearance.colors.colOnLayer1
            }
            StyledText {
                id: side
                visible: root.labelled && text !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: Buddy.elapsed
                font.pixelSize: Appearance.font.pixelSize.small
                font.weight: Font.DemiBold
                font.features: ({ "tnum": 1 })
                color: root.accent
            }
        }
    }
}
