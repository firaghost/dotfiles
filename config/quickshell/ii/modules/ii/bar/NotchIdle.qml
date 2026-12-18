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
    property string quirk: "" // A passing idle expression: wink, squint, wide
    // Where the eyes point, -1 to 1: at the pointer when it is over the face, else wherever the mood says
    readonly property bool watching: petting.hovered
    // The eyes always follow the cursor, wherever it is on screen. Hyprland's socket is asked
    // for it directly: starting hyprctl this often would stall the shell
    property point cursor: Qt.point(-1, -1)
    property point centre: Qt.point(0, 0) // The face, in screen coordinates
    readonly property bool tracking: cursor.x >= 0 && !sleepy
    readonly property real aimX: tracking ? Math.max(-1, Math.min(1, (cursor.x - centre.x) / 380)) : mood === "think" ? 0.55 : mood === "work" ? scan * 0.8 : look
    readonly property real aimY: tracking ? Math.max(-1, Math.min(1, (cursor.y - centre.y) / 320)) : mood === "think" ? -0.35 : sleepy ? 0.3 : 0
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
    readonly property var powers: ["sharingan", "mangekyo", "rinneSharingan", "rinnegan", "sage", "byakugan"]
    property string idleKind: "normal"
    function pick(): string {
        const any = () => powers[Math.floor(Math.random() * powers.length)];
        const r = Math.random();
        if (r < 0.45) return Math.random() < 0.5 ? `normal|${any()}` : `${any()}|normal`;
        if (r < 0.8) return any();
        return `${any()}|${any()}`;
    }
    readonly property string kind: ({
        work: "sharingan", // Spins while it works
        think: "rinnegan",
        ask: "mangekyo|rinnegan",
        listen: "byakugan",
        done: "sage",
        love: "sage",
        error: "rinneSharingan"
    })[mood] ?? idleKind

    // The expression, from the mood: [upper lid 0-1, lid slant (deg, + = angry), iris size, eye size]
    // and a face for the closed-eye ones: happy ^ ^, squeeze > <, sleep —
    readonly property string face: mood === "done" || mood === "love" ? "happy" : mood === "shy" ? "squeeze" : "open"
    readonly property var expression: sleepy ? [0.55, 0, 1, 0.96] : ({
        work: [0.3, 9, 0.92, 1], // Focused: narrowed, a little fierce
        think: [0.18, -4, 0.95, 1], // Looking up and aside, mildly puzzled
        ask: [0, -8, 1.12, 1.14], // Wide open: it needs you
        listen: [0, -5, 1.05, 1.06],
        error: [0.36, 14, 0.7, 1] // Angry: slanted lids, pupils shrunk
    })[mood] ?? (quirk === "wide" ? [0, -8, 0.85, 1.12] : quirk === "squint" ? [0.42, 4, 0.95, 1] : watching || curious ? [0, -6, 1.08, 1.08] : [0.04, 0, 1, 1])

    Timer { // Glances, blinks and the odd idle expression
        interval: 2600
        repeat: true
        running: root.awake
        onTriggered: {
            interval = 1800 + Math.random() * 3200;
            if (Math.random() < 0.45) root.look = Math.round(Math.random() * 2 - 1);
            if (!root.sleepy) blink.restart();
            if (root.idle && !root.watching && root.quirk === "" && Math.random() < 0.18) {
                root.quirk = ["wink", "squint", "wide"][Math.floor(Math.random() * 3)];
                unquirk.restart();
            }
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
        running: root.awake && root.idle
        onTriggered: {
            const transformed = root.idleKind !== "normal";
            root.idleKind = transformed ? (Math.random() < 0.75 ? "normal" : root.pick()) : root.pick();
            interval = root.idleKind === "normal" ? 7000 + Math.random() * 12000 : 4000 + Math.random() * 7000;
        }
        onRunningChanged: if (!running) root.idleKind = "normal"
    }
    SequentialAnimation on scan { // Reading while it works
        running: root.awake && root.mood === "work"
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
        running: root.awake && root.mood === "work"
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

    Item { // Moves as a whole: hops, shakes, pops
        id: body
        property real hop: 0
        property real shake: 0
        property real pop: 1
        width: face.width
        height: face.height
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: shake
        anchors.verticalCenterOffset: hop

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
                scale: body.pop * (1 + 0.03 * breath.level)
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
                            readonly property var shape: root.mood === "think" && index === 0 ? [0.36, -10, 0.95, 0.97] : root.expression
                            property real cover: shape[0]
                            property real slant: shape[1]
                            property real irisSize: shape[2]
                            property real size: shape[3]
                            // 1 open, 0 shown as a closed-eye glyph (^, >, —)
                            property real open: root.face === "open" && !winking ? 1 : 0
                            Behavior on cover { SpringAnimation { spring: 6; damping: 0.42; epsilon: 0.005 } }
                            Behavior on slant { SpringAnimation { spring: 6; damping: 0.42; epsilon: 0.1 } }
                            Behavior on irisSize { SpringAnimation { spring: 6; damping: 0.35; epsilon: 0.005 } }
                            Behavior on size { SpringAnimation { spring: 6; damping: 0.35; epsilon: 0.005 } }
                            Behavior on open { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            readonly property real s: 50 * root.unit * size / 110
                            width: 50 * root.unit * 1.1
                            height: 60 * 50 * root.unit * 1.1 / 110
                            readonly property string opening: "M 6 40 C 18 12 66 2 96 22 C 86 48 40 60 6 40 Z"
                            readonly property color ink: Qt.lighter(pupil.glow, 1.3)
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

                                Item { // The open eye; closing squashes it to its middle line
                                    anchors.fill: parent
                                    opacity: eye.open > 0.3 ? 1 : 0
                                    transform: Scale { origin.y: 34; yScale: Math.max(0.04, eye.open * eyes.lid) }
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
                                        x: 51 - 25 + art.lookX
                                        y: 36 - 25 + art.lookY
                                        scale: 1.08 * eye.morph * eye.irisSize
                                        rotation: ((/haringan|mangekyo/.test(eye.shown) ? root.spin : 0) + eye.morphTurn) * eye.facing
                                        transform: Scale { origin.x: 25; origin.y: 25; yScale: 1.12 }
                                    }
                                    Shape { // The upper lid's shadow on the eye
                                        anchors.fill: parent
                                        preferredRendererType: Shape.CurveRenderer
                                        ShapePath {
                                            fillColor: "transparent"
                                            strokeColor: "#59000000"
                                            strokeWidth: 9
                                            PathSvg { path: "M 6 40 C 18 12 66 2 96 22" }
                                        }
                                    }
                                    Item { // Highlights: fixed to the light, they don't spin with the iris
                                        x: art.lookX
                                        y: art.lookY
                                        Rectangle { x: 34; y: 17; width: 12; height: 12; radius: 6; color: "#F4FFFFFF"; antialiasing: true }
                                        Rectangle { x: 61; y: 41; width: 5; height: 5; radius: 2.5; color: "#C8FFFFFF"; antialiasing: true }
                                    }
                                    Item { // Upper lid: lowered and slanted by the expression (inner corner down is angry)
                                        anchors.fill: parent
                                        clip: true // The lid only ever covers this eye
                                        Item {
                                        anchors.fill: parent
                                        rotation: -eye.slant
                                        transformOrigin: Item.Center
                                        Rectangle {
                                            visible: eye.cover > 0.005
                                            x: -110
                                            y: 4 + 52 * eye.cover - height
                                            width: 330
                                            height: 120
                                            color: root.backdrop
                                            antialiasing: true
                                        }
                                        }
                                    }
                                }
                                Shape { // Outside the opening, in the backdrop (keeps the iris inside the eye)
                                    anchors.fill: parent
                                    opacity: eye.open > 0.3 ? 1 : 0
                                    transform: Scale { origin.y: 34; yScale: Math.max(0.04, eye.open * eyes.lid) }
                                    preferredRendererType: Shape.CurveRenderer
                                    ShapePath {
                                        fillColor: root.backdrop
                                        strokeColor: "transparent"
                                        fillRule: ShapePath.OddEvenFill
                                        PathSvg { path: "M -12 -12 L 122 -12 L 122 76 L -12 76 Z " + eye.opening }
                                    }
                                }
                                Shape { // Upper lash line: heavy in the middle, flicked out at the outer corner; comes down with the lid
                                    anchors.fill: parent
                                    opacity: eye.open > 0.3 ? 1 : 0
                                    transform: Scale { origin.y: 34; yScale: Math.max(0.04, eye.open * eyes.lid) }
                                    rotation: -eye.slant
                                    preferredRendererType: Shape.CurveRenderer
                                    ShapePath {
                                        fillColor: eye.ink
                                        strokeColor: "transparent"
                                        PathSvg { path: "M 3 42 C 14 10 64 -6 98 19 L 108 13 L 102 25 L 96 25 C 66 6 22 14 7 42 Z" }
                                    }
                                    y: 52 * eye.cover * 0.95
                                }
                                Shape { // Lower line: light and short
                                    anchors.fill: parent
                                    opacity: eye.open * (1 - eye.cover) * 0.9
                                    preferredRendererType: Shape.CurveRenderer
                                    ShapePath {
                                        fillColor: "transparent"
                                        strokeColor: "#80FFFFFF"
                                        strokeWidth: 2.6
                                        capStyle: ShapePath.RoundCap
                                        PathSvg { path: "M 34 53 C 52 56 70 50 84 40" }
                                    }
                                }
                                Shape { // Closed-eye glyph: ^ happy (and the wink), > squeezed shut
                                    anchors.fill: parent
                                    opacity: 1 - eye.open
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
                        NumberAnimation { target: eyes; property: "lid"; to: 0.06; duration: 60; easing.type: Easing.InQuad }
                        NumberAnimation { target: eyes; property: "lid"; to: 1; duration: 150; easing.type: Easing.OutBack }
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
