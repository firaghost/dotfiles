import qs
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.services
import QtQuick
import Quickshell.Widgets

MouseArea {
    id: root
    property bool borderless: Config.options.bar.borderless
    readonly property var chargeState: Battery.chargeState
    readonly property bool isCharging: Battery.isCharging
    readonly property bool isPluggedIn: Battery.isPluggedIn
    readonly property real percentage: Battery.percentage
    readonly property bool isLow: percentage <= Config.options.battery.low / 100

    readonly property color accent: isPluggedIn ? "#34C759" : isLow ? "#FF453A" : Appearance.colors.colOnLayer1

    implicitWidth: glyph.implicitWidth
    implicitHeight: Appearance.sizes.barHeight
    cursorShape: Qt.PointingHandCursor
    onClicked: GlobalStates.toggleNotch("system")
    hoverEnabled: !Config.options.bar.tooltips.clickToShow

    Row {
        id: glyph
        anchors.centerIn: parent
        spacing: 1.5
        ClippingRectangle {
            id: cell
            implicitWidth: 31
            implicitHeight: 16
            radius: 5.5
            color: ColorUtils.transparentize(Appearance.colors.colOnLayer1, 0.72)
            Rectangle {
                width: parent.width * root.percentage
                height: parent.height
                color: root.accent
                Behavior on width {
                    NumberAnimation { duration: 400 }
                }
            }
            Row {
                anchors.centerIn: parent
                spacing: -1
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Math.round(root.percentage * 100)
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    color: root.percentage > 0.55 ? "#000000" : "#FFFFFF"
                }
                MaterialSymbol {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.isPluggedIn && root.percentage < 1
                    text: "bolt"
                    fill: 1
                    iconSize: 11
                    color: root.percentage > 0.75 ? "#000000" : "#FFFFFF"
                }
            }
        }
        Rectangle { // Tip
            anchors.verticalCenter: parent.verticalCenter
            width: 2
            height: 6
            radius: 1
            color: root.percentage > 0.98 ? root.accent : cell.color
        }
    }

    BatteryPopup {
        id: batteryPopup
        hoverTarget: root
        open: !GlobalStates.notch && root.containsMouse
    }
}
