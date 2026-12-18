pragma ComponentBehavior: Bound
import qs.modules.common
import qs.modules.common.functions
import QtQuick
import Quickshell.Io

// Four small bars that move with the sound itself: bass, low, mid, treble. They punch and brighten on the beat
Row {
    id: root
    property bool playing: false
    property color color: Appearance.colors.colPrimary
    property list<real> levels: [] // 0-1000
    spacing: 2
    height: 14
    property real kick: 0 // 1 on a beat, then fades
    property real bassAvg: 0
    property double lastBeat: 0
    onLevelsChanged: { // A beat is the bass jumping well above its recent average
        const bass = (levels[0] ?? 0) / 1000;
        const now = Date.now();
        if (bass > bassAvg * 1.3 + 0.08 && now - lastBeat > 220) {
            lastBeat = now;
            kicking.restart();
        }
        bassAvg += (bass - bassAvg) * 0.08;
    }
    NumberAnimation { id: kicking; target: root; property: "kick"; from: 1; to: 0; duration: 380; easing.type: Easing.OutCubic }

    Process {
        running: root.playing
        onRunningChanged: if (!running) root.levels = []
        command: ["cava", "-p", `${FileUtils.trimFileProtocol(Directories.scriptPath)}/cava/bars_config.txt`]
        stdout: SplitParser {
            onRead: data => root.levels = data.split(";").map(p => parseFloat(p)).filter(p => !isNaN(p))
        }
    }
    Repeater {
        model: 4
        Rectangle {
            required property int index
            anchors.verticalCenter: parent.verticalCenter
            width: 3
            height: root.height * Math.min(1, 0.22 + 0.78 * Math.min(1, (root.levels[index] ?? 0) / 850) + 0.3 * root.kick * (1 - index / 4)) // Bass bars punch hardest
            radius: 1.5
            color: Qt.lighter(root.color, 1 + 0.5 * root.kick)
            Behavior on height {
                NumberAnimation { duration: 60 } // Fills the gaps between cava's 30 frames
            }
        }
    }
}
