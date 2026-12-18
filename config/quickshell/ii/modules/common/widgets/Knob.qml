pragma ComponentBehavior: Bound
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import QtQuick

// Rotary knob. Drag up or right to turn it up, or scroll: circling with a mouse is awkward
Item {
    id: root
    property real value: 0
    property string tooltipText: ""
    property real size: 84
    readonly property bool pressed: area.pressed
    readonly property real shown: Math.max(0, Math.min(1, area.pressed ? area.target : value))
    readonly property int ticks: 25
    signal moved(real newValue)

    implicitWidth: size
    implicitHeight: size
    opacity: enabled ? 1 : 0.4
    Accessible.role: Accessible.Dial
    Accessible.name: tooltipText

    property real turn: shown * 270 - 135
    Behavior on turn {
        SmoothedAnimation {
            velocity: -1
            duration: 120
        }
    }

    Repeater {
        model: root.ticks
        Item {
            id: tick
            required property int index
            readonly property real angle: index / (root.ticks - 1) * 270 - 135
            readonly property bool lit: root.shown > 0 && angle <= root.turn + 0.5
            anchors.fill: parent
            rotation: angle
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 2
                height: tick.index % 6 === 0 ? 7 : 5
                radius: 1
                color: tick.lit ? Appearance.colors.colPrimary : ColorUtils.transparentize(Appearance.colors.colOnLayer1, 0.75)
                Behavior on color {
                    animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
                }
            }
        }
    }

    Rectangle { // Rim
        id: rim
        anchors.centerIn: parent
        width: root.size - 24
        height: width
        radius: width / 2
        scale: area.pressed ? 0.96 : 1
        Behavior on scale {
            NumberAnimation {
                duration: 200
                easing.type: Easing.OutBack
            }
        }
        gradient: Gradient {
            GradientStop { position: 0; color: ColorUtils.mix(Appearance.m3colors.m3surfaceContainerHighest, "#ffffff", 0.72) }
            GradientStop { position: 1; color: ColorUtils.mix(Appearance.m3colors.m3surfaceContainerHighest, "#000000", 0.45) }
        }

        Rectangle { // Cap
            anchors.fill: parent
            anchors.margins: 3
            radius: width / 2
            gradient: Gradient {
                GradientStop { position: 0; color: ColorUtils.mix(Appearance.m3colors.m3surfaceContainerHighest, "#000000", 0.75) }
                GradientStop { position: 1; color: ColorUtils.mix(Appearance.m3colors.m3surfaceContainerHighest, "#ffffff", 0.92) }
            }
        }
        Item {
            anchors.fill: parent
            rotation: root.turn
            Rectangle { // Pointer
                anchors.horizontalCenter: parent.horizontalCenter
                y: 6
                width: 4
                height: 9
                radius: 2
                color: Appearance.colors.colPrimary
            }
        }
        StyledText {
            anchors.centerIn: parent
            font.pixelSize: Appearance.font.pixelSize.smallest + 1
            font.weight: Font.DemiBold
            color: Appearance.colors.colOnLayer1
            text: Math.round(root.shown * 100)
        }
    }

    MouseArea {
        id: area
        property real target
        property real startValue
        property point start
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        onPressed: mouse => {
            startValue = target = Math.max(0, Math.min(1, root.value));
            start = Qt.point(mouse.x, mouse.y);
        }
        onPositionChanged: mouse => {
            if (!pressed) return;
            target = Math.max(0, Math.min(1, startValue + ((mouse.x - start.x) - (mouse.y - start.y)) / 180));
            root.moved(target);
        }
        onWheel: wheel => root.moved(Math.max(0, Math.min(1, root.value + (wheel.angleDelta.y > 0 ? 0.04 : -0.04))))
        StyledToolTip {
            extraVisibleCondition: area.containsMouse && !area.pressed && root.tooltipText !== ""
            text: root.tooltipText
        }
    }
}
