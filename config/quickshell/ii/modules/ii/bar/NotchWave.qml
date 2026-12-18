pragma ComponentBehavior: Bound
import qs.services
import qs.modules.common
import qs.modules.common.functions
import QtQuick
import Quickshell.Io

// The sound as it plays, coloured up to where the song is. Click or drag to go elsewhere
MouseArea {
    id: root
    property real value: 0
    property bool playing: false
    property list<real> levels: [] // 0-1000
    property real aimed: 0
    readonly property real shown: pressed ? aimed : value
    readonly property int bars: Math.floor(width / 7)
    signal moved(real value)
    implicitHeight: 44
    hoverEnabled: true
    preventStealing: true
    cursorShape: Qt.PointingHandCursor
    onPressed: mouse => aimed = Math.max(0, Math.min(1, mouse.x / width))
    onPositionChanged: mouse => { if (pressed) aimed = Math.max(0, Math.min(1, mouse.x / width)) }
    onReleased: moved(aimed)

    Process {
        running: root.visible && root.playing
        onRunningChanged: if (!running) root.levels = []
        command: ["cava", "-p", `${FileUtils.trimFileProtocol(Directories.scriptPath)}/cava/raw_output_config.txt`]
        stdout: SplitParser {
            onRead: data => root.levels = data.split(";").map(p => parseFloat(p)).filter(p => !isNaN(p))
        }
    }

    Repeater {
        model: root.bars
        Rectangle {
            required property int index
            readonly property real at: (index + 0.5) / root.bars
            // Lows in the middle, highs towards both ends
            readonly property real level: Math.min(1, (root.levels[Math.floor(Math.abs(at - 0.5) * 2 * (root.levels.length - 1))] ?? 0) / 900)
            x: index * root.width / root.bars
            anchors.verticalCenter: parent.verticalCenter
            width: 4
            height: 4 + level * (root.height - 4)
            radius: 2
            color: at <= root.shown ? AlbumColor.accent : "#40FFFFFF"
        }
    }
    Rectangle { // Where a click would go
        visible: root.containsMouse && root.enabled
        x: Math.max(0, Math.min(root.width - width, root.mouseX - 1))
        width: 2
        height: parent.height
        radius: 1
        color: "white"
        opacity: 0.7
    }
}
