pragma ComponentBehavior: Bound
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Effects

// The buddy's face. Idle it breathes, blinks, looks around and now and then says what is next;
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
    readonly property string words: FocusMode.task ? Translation.tr("Next: %1").arg(FocusMode.task.content) : hour < 5 || hour >= 22 ? Translation.tr("Time to rest") : hour < 12 ? Translation.tr("Good morning") : hour < 18 ? Translation.tr("Good afternoon") : Translation.tr("Good evening")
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
    Timer {
        interval: root.talking ? 5000 : 60000
        repeat: true
        running: root.awake && root.idle && root.showText
        onTriggered: root.talking = !root.talking
        onRunningChanged: if (!running) root.talking = false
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
        anchors.verticalCenterOffset: (root.talking ? -root.height : 0) + hop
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
                    x: root.aimX * (root.big ? 5 * root.unit : 0)
                    y: root.aimY * (root.big ? 3 * root.unit : 2)
                    spacing: (root.big ? 8 : 6) * root.unit
                    Behavior on x {
                        enabled: !(root.big && petting.hovered)
                        SpringAnimation { spring: 4; damping: 0.35 }
                    }
                    Behavior on y {
                        enabled: !(root.big && petting.hovered)
                        SpringAnimation { spring: 4; damping: 0.35 }
                    }
                    Repeater {
                        model: 2
                        Item { // One eye: a glowing rounded square with lids over it, after Anki's Cozmo and Vector
                            id: eye
                            required property int index
                            readonly property real facing: index === 0 ? -1 : 1
                            // Each mood is a set of lids: [upper lid, its tilt, happy curve from below, size]
                            readonly property var target: root.sleepy ? [0.8, 0, 0, 1] : ({
                                shy: [0.9, 0, 0, 1], // Eyes shut while you type a password
                                think: [index === 0 ? 0.32 : 0.12, index === 0 ? -8 : 0, 0, 0.95],
                                work: [0.38, 0, 0.18, 1],
                                ask: [0, 0, 0, 1.15],
                                listen: [0, 0, 0, 1.05 + 0.1 * Buddy.level],
                                done: [0, 0, 0.55, 1.05],
                                love: [0, 0, 0.55, 1.1],
                                error: [0.35, 14 * facing, 0, 1]
                            })[root.mood] ?? [0, 0, 0, root.curious ? 1.08 : 1]
                            property real cover: target[0]
                            property real tilt: target[1]
                            property real smile: target[2]
                            property real size: target[3]
                            Behavior on cover { SpringAnimation { spring: 5; damping: 0.45; epsilon: 0.005 } }
                            Behavior on tilt { SpringAnimation { spring: 5; damping: 0.45; epsilon: 0.1 } }
                            Behavior on smile { SpringAnimation { spring: 5; damping: 0.45; epsilon: 0.005 } }
                            Behavior on size { SpringAnimation { spring: 5; damping: 0.4; epsilon: 0.005 } }
                            // The eye nearer where it looks grows a little
                            readonly property real w: 9 * root.unit * size
                            readonly property real h: Math.max(1.5 * root.unit, 14 * root.unit * size * (1 + 0.1 * root.aimX * facing) * eyes.lid)
                            width: 9 * root.unit * 1.35
                            height: 14 * root.unit * 1.45

                            // Plain shapes the GPU draws as they are: no repaint, no live blur (that was the lag)
                            RectangularShadow {
                                visible: root.big
                                anchors.centerIn: shape
                                width: shape.width
                                height: shape.height * Math.max(0.15, 1 - eye.cover - eye.smile * 0.45)
                                anchors.verticalCenterOffset: shape.height * (eye.cover - eye.smile * 0.45) / 2
                                radius: shape.radius
                                blur: 7 * root.unit
                                spread: root.unit
                                color: Qt.alpha(root.accent, 0.55)
                            }
                            Item {
                                id: shape
                                readonly property real radius: Math.min(width, height) * 0.38
                                anchors.centerIn: parent
                                width: eye.w
                                height: eye.h
                                clip: true
                                Rectangle {
                                    anchors.fill: parent
                                    radius: shape.radius
                                    color: root.accent
                                }
                                Rectangle { // Upper lid, tilted
                                    visible: eye.cover > 0.005
                                    x: -shape.width
                                    y: shape.height * eye.cover - height
                                    width: shape.width * 3
                                    height: shape.height * 2
                                    color: root.backdrop
                                    transform: Rotation {
                                        origin.x: shape.width * 1.5
                                        origin.y: shape.height * 2
                                        angle: eye.tilt
                                    }
                                }
                                Rectangle { // A round cheek from below turns it into a smile
                                    readonly property real r: shape.width * 0.85
                                    visible: eye.smile > 0.005
                                    x: shape.width / 2 - r
                                    y: shape.height - shape.height * eye.smile * 1.1
                                    width: r * 2
                                    height: r * 2
                                    radius: r
                                    color: root.backdrop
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
    StyledText {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: root.talking ? 0 : parent.height
        width: Math.min(implicitWidth, parent.width - 24)
        elide: Text.ElideRight
        text: root.words
        font.pixelSize: Appearance.font.pixelSize.small
        font.weight: Font.Medium
        color: Appearance.colors.colOnLayer1
        Behavior on anchors.verticalCenterOffset {
            NumberAnimation {
                duration: 420
                easing.type: Easing.OutBack
            }
        }
    }
}
