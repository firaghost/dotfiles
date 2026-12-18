pragma ComponentBehavior: Bound
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

// The buddy's face: anime eyes after Naruto's (Sharingan, Rinnegan, Sage...). Idle it breathes, blinks, looks round;
// otherwise it shows what Claude Code is doing. Wiggle the pointer over it to pet it.
Item {
    id: root
    property real unit: 1 // Size of the face; drawn at that size, never scaled, so it stays sharp
    readonly property bool big: unit > 1.5
    property bool awake: true // Shown at all
    property bool curious: false // The pointer is near
    property bool showText: true // Off for the big face in the buddy page
    property real look: 0 // -1, 0 or 1
    property bool talking: false
    property string mood: Buddy.mood // The lock screen sets its own
    readonly property bool idle: mood === "idle"
    readonly property int hour: DateTime.clock.hours
    readonly property bool sleepy: idle && (hour >= 23 || hour < 6) && !curious
    readonly property bool labelled: showText && !idle && mood !== "love" && Buddy.text !== ""
    property color accent: Buddy.accent
    property color backdrop: Appearance.colors.colNotch // What it sits on: the lids are drawn in it
    // Where the eyes point, -1 to 1: at the pointer when it is near, else wherever the mood says
    readonly property real aimX: big && petting.hovered ? Math.max(-1, Math.min(1, (petting.point.position.x - width / 2) / (width / 2))) : mood === "think" ? 0.6 : mood === "work" ? scan : look
    readonly property real aimY: big && petting.hovered ? Math.max(-1, Math.min(1, (petting.point.position.y - height / 2) / (height / 2))) : mood === "think" ? -0.8 : sleepy ? 0.4 : 0
    property real scan: 0
    clip: !big

    Timer {
        interval: 2600
        repeat: true
        running: root.awake
        onTriggered: {
            interval = 1800 + Math.random() * 3500;
            if (Math.random() < 0.45) root.look = Math.round(Math.random() * 2 - 1);
            if (!root.sleepy) blink.restart();
        }
    }
    // Which eye it wears: each mood has its own, and idle it changes now and then
    readonly property var idleKinds: ["sharingan", "rinnegan", "mangekyo", "sage", "byakugan", "rinneSharingan"]
    property string idleKind: "sharingan"
    readonly property string kind: ({
        work: "sharingan", // Spins while it works
        think: "rinnegan",
        ask: "mangekyo",
        listen: "byakugan",
        done: "sage",
        love: "sage",
        error: "rinneSharingan"
    })[mood] ?? idleKind
    Timer {
        interval: 30000
        repeat: true
        running: root.awake && root.idle
        onTriggered: {
            interval = 20000 + Math.random() * 25000;
            const others = root.idleKinds.filter(k => k !== root.idleKind);
            root.idleKind = others[Math.floor(Math.random() * others.length)];
        }
    }
    // Tomoe click round a third of a turn now and then; while it works they spin
    property real spin: 0
    Timer {
        interval: 5000
        repeat: true
        running: root.awake && root.mood !== "work" && (root.kind === "sharingan" || root.kind === "rinneSharingan" || root.kind === "mangekyo")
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
    // A new eye arrives the way it does in the anime: a quick turn, and it changes as it spins
    property string shownKind: kind
    property real morph: 1
    property real morphTurn: 0
    onKindChanged: if (awake) changing.restart(); else shownKind = kind
    SequentialAnimation {
        id: changing
        ParallelAnimation {
            NumberAnimation { target: root; property: "morph"; to: 0.35; duration: 170; easing.type: Easing.InQuad }
            NumberAnimation { target: root; property: "morphTurn"; from: 0; to: 180; duration: 170; easing.type: Easing.InQuad }
        }
        ScriptAction { script: root.shownKind = root.kind }
        ParallelAnimation {
            NumberAnimation { target: root; property: "morph"; to: 1; duration: 420; easing.type: Easing.OutBack; easing.overshoot: 2 }
            NumberAnimation { target: root; property: "morphTurn"; to: 360; duration: 420; easing.type: Easing.OutCubic }
        }
        ScriptAction { script: root.morphTurn = 0 }
    }
    SequentialAnimation on scan { // Reading while it works
        running: root.awake && root.mood === "work"
        loops: Animation.Infinite
        NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
        NumberAnimation { to: -1; duration: 900; easing.type: Easing.InOutSine }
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

    Item { // Moves as a whole: hops, shakes, tilts
        id: body
        property real hop: 0
        property real shake: 0
        property real pop: 1
        width: face.width
        height: face.height
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: (root.labelled || root.big ? 0 : root.look * 9) + shake
        anchors.verticalCenterOffset: hop
        Behavior on anchors.horizontalCenterOffset {
            enabled: !shaking.running
            NumberAnimation {
                duration: 260
                easing.type: Easing.OutBack
            }
        }
        Behavior on anchors.verticalCenterOffset {
            enabled: !hopping.running
            NumberAnimation {
                duration: 420
                easing.type: Easing.OutBack
            }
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
        SequentialAnimation { // A new mood arrives with a little bounce
            id: popping
            NumberAnimation { target: body; property: "pop"; to: 1.15; duration: 120; easing.type: Easing.OutQuad }
            NumberAnimation { target: body; property: "pop"; to: 1; duration: 420; easing.type: Easing.OutBack; easing.overshoot: 2.5 }
        }
        SequentialAnimation { // Happy hops when done
            id: hopping
            loops: 2
            NumberAnimation { target: body; property: "hop"; to: -4 * root.unit; duration: 150; easing.type: Easing.OutQuad }
            NumberAnimation { target: body; property: "hop"; to: 0; duration: 170; easing.type: Easing.InQuad }
        }
        SequentialAnimation { // Shakes its head at an error
            id: shaking
            loops: 3
            NumberAnimation { target: body; property: "shake"; to: -3 * root.unit; duration: 50 }
            NumberAnimation { target: body; property: "shake"; to: 3 * root.unit; duration: 90 }
            NumberAnimation { target: body; property: "shake"; to: 0; duration: 50 }
        }
        Connections {
            target: root
            function onMoodChanged() {
                if (!root.awake) return;
                popping.restart();
                if (root.mood === "done") hopping.restart();
                if (root.mood === "error") shaking.restart();
            }
        }

        Row {
            id: face
            spacing: 14
            Item {
                id: head
                anchors.verticalCenter: parent.verticalCenter
                // Only the eyes tilt and breathe: scaled or rotated text renders blurry
                rotation: root.mood === "think" ? 7 : root.mood === "love" ? -5 : 0
                scale: body.pop * (1 + 0.035 * breath.level)
                Behavior on rotation {
                    NumberAnimation {
                        duration: 500
                        easing.type: Easing.OutBack
                    }
                }
                width: eyes.width
                height: eyes.height
                Row {
                    id: eyes
                    property real lid: 1 // Blinks close it
                    spacing: (root.big ? 7 : 4) * root.unit
                    Repeater {
                        model: 2
                        Item { // One anime eye: an almond, outer corner up, iris looking round inside it
                            id: eye
                            required property int index
                            readonly property real facing: index === 0 ? -1 : 1
                            // Each mood is a set of lids: [upper lid, its tilt, happy curve from below, size]
                            readonly property var target: root.sleepy ? [0.6, 0, 0, 1] : ({
                                shy: [0.92, 0, 0, 1], // Eyes shut while you type a password
                                think: [index === 0 ? 0.3 : 0.12, index === 0 ? -8 : 0, 0, 0.97],
                                work: [0.22, -6 * facing, 0, 1], // Focused: a slight frown
                                ask: [0, 0, 0, 1.12],
                                listen: [0, 0, 0, 1.04 + 0.1 * Buddy.level],
                                done: [0, 0, 0.5, 1.04],
                                love: [0, 0, 0.5, 1.08],
                                error: [0.32, -16 * facing, 0, 1]
                            })[root.mood] ?? [0, 0, 0, root.curious ? 1.08 : 1]
                            property real cover: target[0]
                            property real tilt: target[1]
                            property real smile: target[2]
                            property real size: target[3]
                            Behavior on cover { SpringAnimation { spring: 5; damping: 0.45; epsilon: 0.005 } }
                            Behavior on tilt { SpringAnimation { spring: 5; damping: 0.45; epsilon: 0.1 } }
                            Behavior on smile { SpringAnimation { spring: 5; damping: 0.45; epsilon: 0.005 } }
                            Behavior on size { SpringAnimation { spring: 5; damping: 0.4; epsilon: 0.005 } }
                            // Drawn in a 110×60 box and scaled: every part is a vector shape, so it stays sharp.
                            // Built the way anime eyes are drawn: a heavy upper lash line with a flick at the outer
                            // corner, the iris a tall oval tucked under the upper lid, the lid's shadow, a light
                            // lower line and two highlights
                            readonly property real s: 34 * root.unit * size / 110
                            width: 34 * root.unit * 1.12
                            height: 60 * 34 * root.unit * 1.12 / 110
                            readonly property string opening: "M 6 40 C 18 12 66 2 96 22 C 86 48 40 60 6 40 Z"

                            RectangularShadow { // Glow in the iris's colour
                                visible: root.big
                                anchors.centerIn: parent
                                width: parent.width * 0.8
                                height: parent.height * 0.6 * Math.max(0.1, 1 - eye.cover)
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
                                property real lookY: root.aimY * 5
                                Behavior on lookX { SpringAnimation { spring: 4; damping: 0.35 } }
                                Behavior on lookY { SpringAnimation { spring: 4; damping: 0.35 } }

                                Item {
                                    id: ball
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
                                        kind: root.shownKind
                                        x: 51 - 25 + art.lookX
                                        y: 37 - 25 + art.lookY
                                        scale: 1.08 * root.morph
                                        rotation: (root.spin + root.morphTurn) * eye.facing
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
                                        Rectangle { x: 34; y: 17; width: 11; height: 11; radius: 5.5; color: "#F4FFFFFF"; antialiasing: true }
                                        Rectangle { x: 60; y: 41; width: 5; height: 5; radius: 2.5; color: "#C8FFFFFF"; antialiasing: true }
                                    }
                                    Shape { // Everything outside the opening in the backdrop
                                        anchors.fill: parent
                                        preferredRendererType: Shape.CurveRenderer
                                        ShapePath {
                                            fillColor: root.backdrop
                                            strokeColor: "transparent"
                                            fillRule: ShapePath.OddEvenFill
                                            PathSvg { path: "M -12 -12 L 122 -12 L 122 76 L -12 76 Z " + eye.opening }
                                        }
                                    }
                                    Rectangle { // Upper lid, tilted; blinking pulls it down too
                                        readonly property real cover: Math.max(eye.cover, 1 - eyes.lid)
                                        visible: cover > 0.005
                                        x: -110
                                        y: 6 + 50 * cover - height
                                        width: 330
                                        height: 120
                                        color: root.backdrop
                                        antialiasing: true
                                        transform: Rotation {
                                            origin.x: 165
                                            origin.y: 120
                                            angle: eye.tilt * eye.facing
                                        }
                                    }
                                    Rectangle { // A round cheek from below turns it into a smile
                                        visible: eye.smile > 0.005
                                        x: 51 - 75
                                        y: 60 - 58 * eye.smile
                                        width: 150
                                        height: 150
                                        radius: 75
                                        color: root.backdrop
                                        antialiasing: true
                                    }
                                }
                                Shape { // Lower line: light, short, under the middle
                                    anchors.fill: parent
                                    opacity: 1 - Math.max(eye.cover, eye.smile)
                                    preferredRendererType: Shape.CurveRenderer
                                    ShapePath {
                                        fillColor: "transparent"
                                        strokeColor: "#73FFFFFF"
                                        strokeWidth: 2.4
                                        capStyle: ShapePath.RoundCap
                                        PathSvg { path: "M 34 53 C 52 56 70 50 84 40" }
                                    }
                                }
                                Shape { // Upper lash line: heavy in the middle, thin at the ends, flicked out at the corner.
                                    // It comes down with the lid when the eye closes
                                    anchors.fill: parent
                                    y: 50 * Math.max(eye.cover, 1 - eyes.lid) * 0.9
                                    rotation: eye.cover > 0.05 ? eye.tilt * eye.facing * 0.6 : 0
                                    preferredRendererType: Shape.CurveRenderer
                                    ShapePath {
                                        fillColor: Qt.lighter(pupil.glow, 1.25)
                                        strokeColor: "transparent"
                                        PathSvg { path: "M 3 42 C 14 10 64 -6 98 19 L 108 14 L 102 25 L 96 25 C 66 6 22 14 7 42 Z" }
                                    }
                                }
                            }
                        }
                    }
                    SequentialAnimation {
                        id: blink
                        NumberAnimation { target: eyes; property: "lid"; to: 0.08; duration: 60; easing.type: Easing.InQuad }
                        NumberAnimation { target: eyes; property: "lid"; to: 1; duration: 140; easing.type: Easing.OutBack }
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
