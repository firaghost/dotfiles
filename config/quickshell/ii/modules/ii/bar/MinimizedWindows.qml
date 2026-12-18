pragma ComponentBehavior: Bound
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets

// Minimized windows as icons beside the workspaces.
// The hiding itself is in ~/.config/hypr/custom/minimize.lua
Row {
    id: root
    readonly property var minimized: ToplevelManager.toplevels.values.filter(t => HyprlandData.clientForToplevel(t)?.workspace.name === "special:minimized")
    spacing: 2

    Repeater {
        model: ScriptModel {
            values: root.minimized
        }
        delegate: RippleButton {
            id: icon
            required property var modelData
            readonly property bool containsMouse: hovered // For the popup
            implicitWidth: 26
            implicitHeight: 26
            buttonRadius: 13
            onClicked: Hyprland.dispatch(`hl.dsp.focus({ window = "address:0x${modelData.HyprlandToplevel.address}" })`) // Focusing brings it back
            middleClickAction: () => modelData.close()
            Accessible.name: Translation.tr("Bring back %1").arg(modelData.title)

            contentItem: Item {
                IconImage {
                    anchors.centerIn: parent
                    implicitSize: 18
                    source: Quickshell.iconPath(AppSearch.guessIcon(icon.modelData.appId), "image-missing")
                }
                Rectangle { // Marks it as minimized
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    width: 4
                    height: 2
                    radius: 1
                    color: Appearance.colors.colPrimary
                }
            }
            NumberAnimation on scale {
                from: 0.3
                to: 1
                duration: 300
                easing.type: Easing.OutBack
            }

            StyledPopup {
                hoverTarget: icon
                Column {
                    anchors.centerIn: parent
                    spacing: 6
                    ClippingRectangle {
                        implicitWidth: Math.max(preview.width, 1)
                        implicitHeight: Math.max(preview.height, 1)
                        radius: Appearance.rounding.small
                        color: "transparent"
                        ScreencopyView {
                            id: preview
                            captureSource: icon.modelData
                            constraintSize: Qt.size(260, 170)
                        }
                    }
                    StyledText {
                        width: Math.min(implicitWidth, Math.max(preview.width, 160))
                        elide: Text.ElideRight
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colOnLayer1
                        text: icon.modelData.title
                    }
                }
            }
        }
    }
}
