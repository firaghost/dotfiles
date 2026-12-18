import qs.services
import qs.modules.common.widgets
import QtQuick
import QtQuick.Effects
import Quickshell.Widgets

// The album cover, blurred until only its colours are left, slowly turning behind the player
ClippingRectangle {
    id: root
    property bool shown: false
    color: "transparent"
    visible: opacity > 0
    opacity: shown && cover.status === Image.Ready ? 1 : 0
    Behavior on opacity {
        NumberAnimation { duration: 450 }
    }

    Item {
        anchors.centerIn: parent
        width: 820
        height: 820
        layer.enabled: true // Blurred once; only the result turns
        rotation: 0
        RotationAnimation on rotation {
            from: 0
            to: 360
            duration: 90000
            loops: Animation.Infinite
            running: root.visible
            paused: running && !MprisController.isPlaying
        }
        StyledImage {
            id: cover
            anchors.fill: parent
            visible: false
            source: MprisController.activePlayer?.trackArtUrl ?? ""
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(96, 96)
        }
        MultiEffect {
            anchors.fill: parent
            source: cover
            blurEnabled: true
            blur: 1
            blurMax: 64
            blurMultiplier: 1.5
            saturation: 0.5
        }
    }
    Rectangle { // Dark covers would leave it plain black
        anchors.fill: parent
        color: AlbumColor.accent
        opacity: 0.22
    }
    Rectangle { // Black at the screen edge, so it still reads as the notch
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "black" }
            GradientStop { position: 0.12; color: "#F0000000" }
            GradientStop { position: 0.55; color: "#98000000" }
            GradientStop { position: 1; color: "#88000000" }
        }
    }
}
