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
    // Music (mood "vibe"): cava's levels (bass first, 0-1000). It finds the beats and the tempo in them,
    // nods once per beat and sways every two, and reads the song's energy to match its vibe:
    // chill (heavy lids, eyes often closed, small nods), groove, or hype (wide eyes, big bounces)
    property var levels: []
    property color albumTint: "#FF6EB4" // The album art's colour: its eyes take it
    property real energy: 0.3
    property real bassAverage: 0
    property real lastBeat: 0
    property real beatGap: 520 // ms between beats, measured
    property int beats: 0
    property real danceLook: 0 // Where the eyes glance on the beat: left, right, left...
    property real flick: 0 // Lids flicking up on the beat (eyebrows)
    function noteOut() { // A music note floats up from the face
        for (let i = 0; i < notes.count; i++) {
            const n = notes.itemAt(i);
            if (n && !n.busy) {
                n.launch();
                return;
            }
        }
    }
    readonly property string vibeStyle: energy < 0.24 ? "chill" : energy > 0.46 ? "hype" : "groove"
    onLevelsChanged: {
        if (mood !== "vibe" || !levels.length) return;
        const bass = Math.min(1, levels[0] / 900), mean = Math.min(1, levels.reduce((a, b) => a + b, 0) / levels.length / 900);
        energy = energy * 0.985 + mean * 0.015;
        const now = Date.now(), gap = now - lastBeat;
        if (bass > bassAverage * 1.3 + 0.07 && gap > 250) {
            if (gap < 1100) beatGap = beatGap * 0.8 + gap * 0.2;
            lastBeat = now;
            nod.restart();
            squash.restart();
            const chill = vibeStyle === "chill";
            if (!chill || beats % 2 === 0) danceLook = chill ? (danceLook > 0 ? -0.4 : 0.4) : (beats % 2 ? 0.75 : -0.75);
            if (!chill) flicking.restart();
            if (Math.random() < ({ chill: 0.12, groove: 0.25, hype: 0.4 })[vibeStyle]) noteOut();
            if (mean > 0.8 && energy < 0.55 && quirk === "") react("drop", 2200); // The drop: star eyes
            if (++beats % 4 === 0 && Math.random() < 0.35 && quirk === "") blink.restart(); // On the downbeat
        }
        bassAverage = bassAverage * 0.9 + bass * 0.1;
    }

    // What you are doing, from the focused window: it watches videos with you, reads code with you...
    readonly property string scene: {
        const w = ToplevelManager.activeToplevel, a = (w?.appId ?? "").toLowerCase(), t = (w?.title ?? "").toLowerCase();
        if (/youtube|netflix|twitch|prime video|crunchyroll|disney\+|anime/.test(t) || /stremio|mpv|vlc|celluloid|haruna/.test(a)) return "video";
        if (/steam_app|lutris|heroic|minecraft|gamescope|retroarch/.test(a)) return "game";
        if (/^code|cursor|zed|jetbrains|idea|pycharm|webstorm|neovide|android-studio/.test(a)) return "code";
        if (/kitty|foot|alacritty|wezterm|ghostty|konsole|terminal/.test(a)) return "terminal";
        if (/discord|vesktop|telegram|whatsapp|signal|slack|element|teams/.test(a + " " + t)) return "chat";
        return "";
    }
    readonly property string sceneKind: ({ video: "galaxy", game: "sharingan", code: "sixEyes", terminal: "cat" })[scene] ?? "normal"
    readonly property var sceneLook: ({
        video: [0, -6, 1.12, 1.08], // Wide and glossy, hooked on the video
        game: [0.26, 8, 0.95, 1], // Locked in
        code: [0.2, 4, 0.95, 1], // Reading along
        terminal: [0.24, 6, 0.95, 1] // Hacker squint
    })[scene] ?? [0.04, 0, 1, 1]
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
        if (travel > 7000 && quirk !== "dizzy" && (idle || mood === "work" || mood === "think")) {
            travel = 0;
            react("dizzy", 2800);
        }
    }
    function react(what: string, ms: int) {
        quirk = what;
        unquirk.interval = ms;
        unquirk.restart();
    }
    readonly property real aimX: tracking && !(mood === "shy") ? Math.max(-1, Math.min(1, (cursor.x - centre.x) / 380)) : mood === "shy" ? look * 0.6 : mood === "think" ? 0.55 : mood === "work" || (idle && scene === "code") ? scan * 0.8 : idle && scene === "video" ? 0 : mood === "vibe" ? danceLook : look
    readonly property real aimY: tracking && !(mood === "shy") ? Math.max(-1, Math.min(1, (cursor.y - centre.y) / 320)) : mood === "shy" ? 0.9 : mood === "think" ? -0.35 : sleepy ? 0.3 : idle && scene === "video" ? 0.35 : 0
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
    readonly property var powers: ["sharingan", "mangekyo", "rinneSharingan", "rinnegan", "sage", "byakugan", "star", "galaxy", "cat", "crystal", "sixEyes", "ringed"]
    property string idleKind: "normal"
    function pick(): string {
        const any = () => powers[Math.floor(Math.random() * powers.length)];
        const r = Math.random();
        if (r < 0.45) return Math.random() < 0.5 ? `normal|${any()}` : `${any()}|normal`;
        if (r < 0.8) return any();
        return `${any()}|${any()}`;
    }
    readonly property string kind: quirk === "dizzy" ? "spiral" : quirk === "drop" ? "star" : ({
        work: "sharingan", // Spins while it works
        think: "rinnegan",
        ask: "mangekyo|rinnegan",
        listen: "sixEyes",
        done: "star", // Sparkling star eyes, not ^ ^
        love: "star",
        error: "rinneSharingan"
        // vibe: whatever it has transformed into, else its usual eyes
    })[mood] ?? (idleKind !== "normal" ? idleKind : idle ? sceneKind : mood === "vibe" ? "album" : "normal")

    // The expression, from the mood: [upper lid 0-1, lid slant (deg, + = angry), iris size, eye size]
    // and a face for the closed-eye ones: happy ^ ^, squeeze > <, sleep —
    readonly property string face: "open" // Closed-eye glyphs (^ ^, > <) are gone: lids close for real
    readonly property var expression: sleepy ? [0.55, 0, 1, 0.96] : ({
        // Password: eyes shut... mostly. Now and then it peeks at what you type, and snaps shut again
        shy: quirk === "peek" ? [0.62, -4, 1, 1] : [1, 0, 1, 1],
        vibe: quirk === "drop" ? [0, -10, 1.15, 1.12] : quirk === "feel" ? [0.92, -4, 1, 1] : vibeStyle === "chill" ? [0.44, -3, 1, 1] : vibeStyle === "hype" ? [0, -8, 1.08, 1.08] : [0.26, -5, 1, 1.02],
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
            if (root.mood === "vibe" && root.quirk === "" && Math.random() < ({ chill: 0.5, groove: 0.25, hype: 0.08 })[root.vibeStyle])
                root.react(Math.random() < 0.75 ? "feel" : "wink", root.vibeStyle === "chill" ? 2600 : 1500); // Eyes closed, feeling it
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
        running: root.awake && (root.idle || root.mood === "vibe")
        onTriggered: {
            const transformed = root.idleKind !== "normal";
            root.idleKind = transformed ? (Math.random() < 0.75 ? "normal" : root.pick()) : root.pick();
            interval = root.idleKind === "normal" ? 7000 + Math.random() * 12000 : 4000 + Math.random() * 7000;
        }
        onRunningChanged: if (!running) root.idleKind = "normal"
    }
    SequentialAnimation on scan { // Reading while it works
        running: root.awake && (root.mood === "work" || (root.idle && root.scene === "code"))
        loops: Animation.Infinite
        NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
        NumberAnimation { to: -1; duration: 900; easing.type: Easing.InOutSine }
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
        duration: 1300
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

    Repeater { // Music notes floating up in the album's colour
        id: notes
        model: 4
        Text {
            id: note
            property bool busy: false
            visible: busy
            text: Math.random() < 0.5 ? "♪" : "♫"
            color: Qt.lighter(root.albumTint, 1.3)
            font.pixelSize: Math.max(8, 15 * root.unit)
            function launch() {
                busy = true;
                text = Math.random() < 0.5 ? "♪" : "♫";
                x = root.width * (0.15 + Math.random() * 0.7);
                rise.restart();
            }
            ParallelAnimation {
                id: rise
                NumberAnimation { target: note; property: "y"; from: root.height * 0.55; to: -note.height * 0.4; duration: 1300; easing.type: Easing.OutSine }
                NumberAnimation { target: note; property: "x"; to: note.x + (Math.random() - 0.5) * 14 * root.unit; duration: 1300; easing.type: Easing.InOutSine }
                NumberAnimation { target: note; property: "rotation"; from: -15; to: 15; duration: 1300 }
                SequentialAnimation {
                    NumberAnimation { target: note; property: "opacity"; from: 0; to: 0.95; duration: 200 }
                    PauseAnimation { duration: 600 }
                    NumberAnimation { target: note; property: "opacity"; to: 0; duration: 500 }
                }
                onFinished: note.busy = false
            }
        }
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
        property real bob: 0 // Nods on each beat
        SequentialAnimation {
            id: nod
            readonly property real depth: ({ chill: 1.4, groove: 2.6, hype: 4.2 })[root.vibeStyle] * root.unit
            NumberAnimation { target: body; property: "bob"; to: nod.depth; duration: 80; easing.type: Easing.OutQuad }
            NumberAnimation { target: body; property: "bob"; to: 0; duration: Math.max(150, root.beatGap * 0.7); easing.type: Easing.InOutSine }
        }
        // Cartoon bounce on the beat: squashes down, springs back
        property real squashY: 1
        SequentialAnimation {
            id: squash
            readonly property real amount: ({ chill: 0.05, groove: 0.1, hype: 0.15 })[root.vibeStyle]
            NumberAnimation { target: body; property: "squashY"; to: 1 - squash.amount; duration: 70; easing.type: Easing.OutQuad }
            NumberAnimation { target: body; property: "squashY"; to: 1; duration: 340; easing.type: Easing.OutBack; easing.overshoot: 3 }
        }
        SequentialAnimation {
            id: flicking
            NumberAnimation { target: root; property: "flick"; to: 1; duration: 60 }
            NumberAnimation { target: root; property: "flick"; to: 0; duration: 220; easing.type: Easing.InQuad }
        }
        property real sway: 0 // Side to side every two beats
        SequentialAnimation on sway {
            running: root.awake && root.mood === "vibe"
            loops: Animation.Infinite
            NumberAnimation { to: root.vibeStyle === "hype" ? 3 : 5; duration: root.beatGap; easing.type: Easing.InOutSine }
            NumberAnimation { to: root.vibeStyle === "hype" ? -3 : -5; duration: root.beatGap * 2; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0; duration: root.beatGap; easing.type: Easing.InOutSine }
            onRunningChanged: if (!running) body.sway = 0
        }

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
                if (!root.awake) return;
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
                scale: body.pop * (1 + 0.03 * breath.level + body.bob / root.unit * 0.006)
                transform: Scale { // Squash and stretch, from the bottom
                    origin.x: head.width / 2
                    origin.y: head.height
                    yScale: body.squashY
                    xScale: 2 - body.squashY
                }
                property real wobble: 0
                rotation: wobble + body.sway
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
                            property real cover: shape[0] * (1 - 0.8 * root.flick)
                            property real hop: 0 // The eyes take turns popping on the beat
                            y: -hop
                            Connections {
                                target: root
                                enabled: root.mood === "vibe" && root.vibeStyle !== "chill"
                                function onBeatsChanged() {
                                    if (root.beats % 2 === eye.index) popping2.restart();
                                }
                            }
                            SequentialAnimation {
                                id: popping2
                                NumberAnimation { target: eye; property: "hop"; to: 2.2 * root.unit; duration: 80; easing.type: Easing.OutQuad }
                                NumberAnimation { target: eye; property: "hop"; to: 0; duration: 260; easing.type: Easing.OutBounce }
                            }
                            property real slant: shape[1]
                            property real irisSize: shape[2]
                            property real size: shape[3]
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
                            readonly property var shut: [[6, 40], [40, 60], [86, 48], [96, 22]]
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
                                property real lookX: root.aimX * 13 * eye.facing
                                property real lookY: root.aimY * 6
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
                                        tint: root.albumTint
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
                        readonly property bool heavy: root.sleepy || root.quirk === "bored"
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
