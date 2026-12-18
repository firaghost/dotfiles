pragma ComponentBehavior: Bound
import qs.modules.common
import qs.modules.common.functions
import QtQuick
import QtQuick.Shapes
import Quickshell.Io

// Mirrored visualiser: bass in the middle, treble at the edges. It kicks and glows on the beat; peak caps fall with gravity
Item {
    id: root
    property bool playing: false
    property color color: Appearance.colors.colPrimary
    property list<real> levels: [] // 0-1000, bass first
    readonly property int bands: 6 // Must match bars in cava/bars_config.txt
    property real kick: 0 // 1 on a beat, then fades
    property real bassAvg: 0
    property double lastBeat: 0
    implicitWidth: (bands * 2 - 1) * 5 - 2
    implicitHeight: 18

    onLevelsChanged: { // A beat is the bass jumping well above its recent average
        const bass = (levels[0] ?? 0) / 1000;
        const now = Date.now();
        if (bass > bassAvg * 1.3 + 0.08 && now - lastBeat > 220) {
            lastBeat = now;
            kicking.restart();
        }
        bassAvg += (bass - bassAvg) * 0.08;
    }
    NumberAnimation { id: kicking; target: root; property: "kick"; from: 1; to: 0; duration: 420; easing.type: Easing.OutCubic }

    Process {
        running: root.playing
        onRunningChanged: if (!running) root.levels = []
        command: ["cava", "-p", `${FileUtils.trimFileProtocol(Directories.scriptPath)}/cava/bars_config.txt`]
        stdout: SplitParser {
            onRead: data => root.levels = data.split(";").map(p => parseFloat(p)).filter(p => !isNaN(p))
        }
    }

    Shape { // Glow that flashes behind the bars on each beat
        anchors.centerIn: parent
        width: root.width * 1.5
        height: root.height * 1.6
        opacity: 0.55 * root.kick
        scale: 0.7 + 0.4 * root.kick
        visible: opacity > 0.01
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            fillGradient: RadialGradient {
                centerX: root.width * 0.75; centerY: root.height * 0.8
                focalX: centerX; focalY: centerY
                centerRadius: root.width * 0.75
                GradientStop { position: 0; color: Qt.alpha(root.color, 0.9) }
                GradientStop { position: 1; color: "transparent" }
            }
            PathRectangle { width: root.width * 1.5; height: root.height * 1.6; radius: height / 2 }
        }
    }

    Repeater {
        model: root.bands * 2 - 1
        Item {
            id: bar
            required property int index
            readonly property int band: Math.abs(index - (root.bands - 1)) // 0 in the middle
            readonly property real level: Math.min(1, (root.levels[band] ?? 0) / 850)
            readonly property real reach: Math.min(1, 0.16 + 0.84 * level + 0.3 * root.kick * (1 - band / root.bands)) // The middle punches on the kick
            property real peak: 0.16
            onReachChanged: if (reach >= peak) {
                peak = reach;
                falling.restart();
            }
            SequentialAnimation {
                id: falling
                PauseAnimation { duration: 140 }
                NumberAnimation { target: bar; property: "peak"; to: 0.16; duration: 650; easing.type: Easing.InQuad } // Gravity
            }
            x: index * 5
            width: 3
            height: root.height
            Rectangle {
                anchors.centerIn: parent
                width: 3
                height: Math.max(3, (root.height - 5) * bar.reach)
                radius: 1.5
                gradient: Gradient {
                    GradientStop { position: 0; color: root.color }
                    GradientStop { position: 0.5; color: Qt.lighter(root.color, 1.35 + 0.6 * root.kick) }
                    GradientStop { position: 1; color: root.color }
                }
                Behavior on height { NumberAnimation { duration: 35 } } // Smooths between cava frames
            }
            Repeater { // Peak caps, above and below
                model: [-1, 1]
                Rectangle {
                    required property int modelData
                    width: 3
                    height: 1.5
                    radius: 0.75
                    color: Qt.lighter(root.color, 1.6)
                    opacity: bar.peak > 0.25 ? 0.9 : 0
                    y: bar.height / 2 + modelData * ((root.height - 5) * bar.peak / 2 + 1.5) - height / 2
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                }
            }
        }
    }
}
