import qs
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import Quickshell
import Quickshell.Wayland

// Thin frame around the screen that the bar and side panels grow out of. Top-bar layout only.
Scope {
    id: root
    readonly property bool shown: GlobalStates.barOpen && !GlobalStates.screenLocked && !Config.options.bar.bottom && !Config.options.bar.vertical && Config.options.bar.cornerStyle === 0
    readonly property real thickness: Appearance.sizes.frameThickness
    readonly property real rounding: Appearance.rounding.screenRounding

    component Edge: PanelWindow {
        visible: root.shown
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "quickshell:frame"
        mask: Region {}
    }

    component Side: Edge {
        visible: root.shown && root.thickness > 0 // A layer cannot be 0px wide
        implicitWidth: root.thickness
        anchors {
            top: true
            bottom: true
        }
        margins {
            top: Appearance.sizes.barHeight
            bottom: root.thickness + root.rounding
        }
        Rectangle {
            anchors.fill: parent
            color: Appearance.colors.colLayer0
        }
    }

    Variants {
        model: Quickshell.screens

        Scope {
            id: monitorScope
            required property ShellScreen modelData

            Side {
                screen: monitorScope.modelData
                anchors.left: true
            }
            Side {
                screen: monitorScope.modelData
                anchors.right: true
            }
            Edge { // Bottom strip with both inner corners
                screen: monitorScope.modelData
                implicitHeight: root.thickness + root.rounding
                anchors {
                    left: true
                    right: true
                    bottom: true
                }
                Rectangle {
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                    }
                    height: root.thickness
                    color: Appearance.colors.colLayer0
                }
                Rectangle {
                    anchors.left: parent.left
                    width: root.thickness
                    height: root.rounding
                    color: Appearance.colors.colLayer0
                }
                Rectangle {
                    anchors.right: parent.right
                    width: root.thickness
                    height: root.rounding
                    color: Appearance.colors.colLayer0
                }
                RoundCorner {
                    visible: !GlobalStates.sidebarLeftOpen // The open panel covers this corner
                    x: root.thickness
                    implicitSize: root.rounding
                    color: Appearance.colors.colLayer0
                    corner: RoundCorner.CornerEnum.BottomLeft
                }
                RoundCorner {
                    visible: !GlobalStates.sidebarRightOpen
                    x: parent.width - root.thickness - root.rounding
                    implicitSize: root.rounding
                    color: Appearance.colors.colLayer0
                    corner: RoundCorner.CornerEnum.BottomRight
                }
            }
        }
    }
}

