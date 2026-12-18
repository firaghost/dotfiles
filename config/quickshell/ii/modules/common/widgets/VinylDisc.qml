pragma ComponentBehavior: Bound
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets

// A record with the cover as its label. Keeps its angle when paused, like a real one
Item {
    id: root
    property string artUrl
    property bool spinning: false
    property real size: 96
    implicitWidth: size
    implicitHeight: size

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: "#141213"
        border.width: 1
        border.color: "#33ffffff"
    }
    Repeater { // Grooves
        model: 5
        Rectangle {
            required property int index
            anchors.centerIn: parent
            width: root.size * (0.93 - index * 0.06)
            height: width
            radius: width / 2
            color: "transparent"
            border.width: 1
            border.color: index % 2 ? "#0cffffff" : "#1affffff"
        }
    }
    Shape { // Light catching the grooves; stays still while the record turns
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            fillGradient: ConicalGradient {
                centerX: root.size / 2
                centerY: root.size / 2
                angle: 20
                GradientStop { position: 0.00; color: "#00ffffff" }
                GradientStop { position: 0.10; color: "#38ffffff" }
                GradientStop { position: 0.20; color: "#00ffffff" }
                GradientStop { position: 0.50; color: "#00ffffff" }
                GradientStop { position: 0.60; color: "#38ffffff" }
                GradientStop { position: 0.70; color: "#00ffffff" }
                GradientStop { position: 1.00; color: "#00ffffff" }
            }
            PathAngleArc {
                centerX: root.size / 2
                centerY: root.size / 2
                radiusX: root.size / 2 - 1
                radiusY: radiusX
                startAngle: 0
                sweepAngle: 360
            }
        }
    }
    ClippingRectangle {
        id: label
        anchors.centerIn: parent
        width: Math.round(root.size * 0.6)
        height: width
        radius: width / 2
        color: Appearance.colors.colSecondaryContainer

        MaterialSymbol {
            anchors.centerIn: parent
            visible: art.status !== Image.Ready
            text: "music_note"
            fill: 1
            iconSize: label.width * 0.45
            color: Appearance.colors.colOnSecondaryContainer
        }
        StyledImage {
            id: art
            anchors.fill: parent
            source: root.artUrl
            fillMode: implicitWidth > implicitHeight * 1.8 ? Image.PreserveAspectFit : Image.PreserveAspectCrop // Wide logos stay readable
            sourceSize.height: root.size * 1.5
            asynchronous: true
            smooth: true

            RotationAnimation on rotation { // Turns the picture, not its frame: a turning edge looks jagged
                running: true
                paused: !root.spinning
                from: 0
                to: 360
                duration: 9000
                loops: Animation.Infinite
            }
        }
    }
    Rectangle { // Spindle
        anchors.centerIn: parent
        width: Math.max(4, root.size * 0.065)
        height: width
        radius: width / 2
        color: "#141213"
        border.width: 1
        border.color: "#66ffffff"
    }
}
