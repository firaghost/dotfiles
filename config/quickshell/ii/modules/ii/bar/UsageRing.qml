import qs.modules.common
import qs.modules.common.widgets
import QtQuick

// Ring with a percentage inside, a name and a detail under it
Column {
    id: root
    property real value: 0
    property string icon
    property string label
    property string detail
    property string text: `${Math.round(value * 100)}%`
    property color color: Appearance.colors.colPrimary
    property int size: 84
    spacing: 8

    CircularProgress {
        anchors.horizontalCenter: parent.horizontalCenter
        implicitSize: root.size
        lineWidth: 7
        value: Math.max(0, Math.min(1, root.value))
        colPrimary: root.color
        colSecondary: Appearance.colors.colLayer2
        Column {
            anchors.centerIn: parent
            spacing: -2
            MaterialSymbol {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.icon
                fill: 1
                iconSize: 18
                color: root.color
            }
            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.text
                font.pixelSize: Appearance.font.pixelSize.normal
                font.weight: Font.DemiBold
                color: Appearance.colors.colOnLayer1
            }
        }
    }
    Column {
        visible: root.label !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.label
            width: Math.min(implicitWidth, 110)
            elide: Text.ElideRight
            font.weight: Font.Medium
            color: Appearance.colors.colOnLayer1
        }
        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: text !== ""
            text: root.detail
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.colors.colSubtext
        }
    }
}
