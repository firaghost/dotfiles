pragma ComponentBehavior: Bound
import qs.modules.common
import qs.modules.common.functions
import QtQuick
import Quickshell.Io

// Four small bars that move with the sound itself: bass, low, mid, treble
Row {
    id: root
    property bool playing: false
    property color color: Appearance.colors.colPrimary
    property list<real> levels: [] // 0-1000
    spacing: 2
    height: 14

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
            height: root.height * (0.22 + 0.78 * Math.min(1, (root.levels[index] ?? 0) / 850))
            radius: 1.5
            color: root.color
            Behavior on height {
                NumberAnimation { duration: 60 } // Fills the gaps between cava's 30 frames
            }
        }
    }
}
