import qs
import qs.modules.common
import qs.modules.common.functions
import qs.services
import QtQuick

MouseArea {
    id: root
    implicitWidth: meters.implicitWidth
    implicitHeight: Appearance.sizes.barHeight
    cursorShape: Qt.PointingHandCursor
    onClicked: GlobalStates.toggleNotch("system")
    hoverEnabled: !Config.options.bar.tooltips.clickToShow

    Row { // Memory, processor, swap
        id: meters
        anchors.centerIn: parent
        spacing: 3
        Meter {
            value: ResourceUsage.memoryUsedPercentage
            color: Appearance.m3colors.m3primary
        }
        Meter {
            value: ResourceUsage.cpuUsage
            color: Appearance.m3colors.m3tertiary
        }
        Meter {
            visible: ResourceUsage.swapTotal > 0
            value: ResourceUsage.swapUsedPercentage
            color: Appearance.m3colors.m3secondary
        }
    }

    component Meter: Item {
        id: meter
        property real value: 0
        property alias color: level.color
        width: 5
        height: 17
        Rectangle {
            anchors.fill: parent
            radius: 2.5
            color: ColorUtils.transparentize(Appearance.colors.colOnLayer1, 0.82)
        }
        Rectangle {
            id: level
            anchors.bottom: parent.bottom
            width: parent.width
            height: Math.max(width, parent.height * Math.min(1, meter.value))
            radius: 2.5
            Behavior on height {
                NumberAnimation { duration: 400 }
            }
        }
    }

    ResourcesPopup {
        hoverTarget: root
        open: !GlobalStates.notch && root.containsMouse
    }
}
