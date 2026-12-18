pragma ComponentBehavior: Bound
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Effects

// Lyrics that scroll with the song. Click a line to go there
ListView {
    id: root
    clip: true
    model: Lyrics.lines
    currentIndex: Lyrics.index
    spacing: 10
    boundsBehavior: Flickable.StopAtBounds
    preferredHighlightBegin: height * 0.3
    preferredHighlightEnd: height * 0.3 + 30
    highlightRangeMode: browsing.running || moving ? ListView.NoHighlightRange : ListView.ApplyRange
    highlightMoveDuration: 650
    highlightMoveVelocity: -1
    header: Item { implicitHeight: root.height * 0.3 }
    footer: Item { implicitHeight: root.height * 0.6 }
    onMovementEnded: browsing.restart()
    Timer { // Scrolled by hand: stay there for a moment
        id: browsing
        interval: 2500
    }

    layer.enabled: true
    layer.effect: MultiEffect {
        maskEnabled: true
        maskSource: fade
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
    }
    Rectangle {
        id: fade
        parent: root.parent
        width: root.width
        height: root.height
        visible: false
        layer.enabled: true
        gradient: Gradient {
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: 0.25; color: "white" }
            GradientStop { position: 0.6; color: "white" }
            GradientStop { position: 1; color: "transparent" }
        }
    }

    delegate: StyledText {
        id: line
        required property int index
        required property var modelData
        readonly property int away: Math.abs(index - Lyrics.index)
        readonly property bool current: away === 0
        width: root.width
        wrapMode: Text.Wrap
        text: modelData.text || "• • •"
        font.pixelSize: 22
        font.weight: Font.Bold
        color: "white"
        opacity: current ? 1 : touch.containsMouse ? 0.75 : Math.max(0.16, 0.42 - away * 0.07)
        scale: current ? 1 : 0.94
        transformOrigin: Item.Left
        Behavior on opacity {
            NumberAnimation { duration: 400 }
        }
        Behavior on scale {
            NumberAnimation {
                duration: 500
                easing.type: Easing.OutBack
            }
        }
        MouseArea {
            id: touch
            anchors.fill: parent
            enabled: Lyrics.player?.canSeek ?? false
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                browsing.stop();
                Lyrics.seek(line.modelData.time);
            }
        }
    }
}
