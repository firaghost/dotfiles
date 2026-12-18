import qs.modules.common
import qs.modules.common.widgets
import QtQuick

// A conversation's status mark: spins while working, pulses when it needs you, ticks when done
Item {
    id: mark
    property var info
    implicitWidth: 18
    implicitHeight: 18
    MaterialSymbol { // Working
        anchors.centerIn: parent
        visible: mark.info.kind === "work"
        text: "progress_activity"
        iconSize: 18
        color: mark.info.color
        RotationAnimation on rotation {
            running: mark.info.kind === "work" && mark.visible
            from: 0
            to: 360
            duration: 900
            loops: Animation.Infinite
        }
    }
    Rectangle { // Needs you
        anchors.centerIn: parent
        visible: mark.info.kind === "ask"
        width: 9
        height: 9
        radius: 4.5
        color: mark.info.color
        Rectangle {
            anchors.centerIn: parent
            width: 9
            height: 9
            radius: 4.5
            color: "transparent"
            border.width: 1.5
            border.color: mark.info.color
            SequentialAnimation on scale {
                running: mark.info.kind === "ask" && mark.visible
                loops: Animation.Infinite
                NumberAnimation { from: 1; to: 2.3; duration: 1000; easing.type: Easing.OutQuad }
            }
            SequentialAnimation on opacity {
                running: mark.info.kind === "ask" && mark.visible
                loops: Animation.Infinite
                NumberAnimation { from: 0.9; to: 0; duration: 1000; easing.type: Easing.OutQuad }
            }
        }
    }
    MaterialSymbol { // Done or failed
        anchors.centerIn: parent
        visible: mark.info.kind === "done" || mark.info.kind === "error"
        text: mark.info.kind === "done" ? "check_circle" : "error"
        fill: 1
        iconSize: 17
        color: mark.info.color
    }
    Rectangle { // Resting
        anchors.centerIn: parent
        visible: mark.info.kind === "idle"
        width: 7
        height: 7
        radius: 3.5
        color: mark.info.color
    }
}
