import qs.modules.common
import qs.modules.common.widgets
import QtQuick

// Rounded button with a symbol, words or both
RippleButton {
    id: root
    property string symbol
    property string caption
    property color contentColor: toggled ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer1
    implicitHeight: 32
    implicitWidth: Math.max(implicitHeight, content.implicitWidth + 26)
    buttonRadius: implicitHeight / 2
    colBackground: Appearance.colors.colLayer2
    Accessible.name: caption
    contentItem: Item {
        Row {
            id: content
            anchors.centerIn: parent
            spacing: 6
            MaterialSymbol {
                visible: root.symbol !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: root.symbol
                fill: 1
                iconSize: 18
                color: root.contentColor
            }
            StyledText {
                visible: text !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: root.caption
                font.weight: Font.Medium
                color: root.contentColor
            }
        }
    }
}
