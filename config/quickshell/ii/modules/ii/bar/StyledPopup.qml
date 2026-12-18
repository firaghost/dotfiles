import qs
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import Quickshell
import Quickshell.Wayland

// Details that unfold from the bar, in the same black shape and motion as the notch
LazyLoader {
    id: root

    property Item hoverTarget
    default property Item contentItem
    property bool open: hoverTarget?.containsMouse ?? false
    property real hoverDelay: 300
    property bool shown: false
    property bool pointerInside: false
    property bool keyboard: false // Has something to type in
    property bool busy: false // Stays open without the pointer
    readonly property bool vertical: Config.options.bar.vertical
    readonly property bool bottom: Config.options.bar.bottom
    readonly property bool hold: open || pointerInside || (shown && busy)
    onHoldChanged: {
        if (hold) {
            closeDelay.stop();
            if (!shown) openDelay.restart();
        } else {
            openDelay.stop();
            closeDelay.restart();
        }
    }

    property list<QtObject> timers: [
        Timer {
            id: openDelay
            interval: root.hoverDelay
            onTriggered: root.shown = root.active = true
        },
        Timer {
            id: closeDelay
            interval: 100
            onTriggered: root.shown = false
        }
    ]
    active: false

    component: PanelWindow {
        id: popupWindow
        readonly property real shoulder: 16
        readonly property point origin: root.QsWindow?.mapFromItem(root.hoverTarget, root.hoverTarget.width / 2, root.hoverTarget.height / 2) ?? Qt.point(0, 0)
        color: "transparent"

        anchors.left: !root.vertical || !root.bottom
        anchors.right: root.vertical && root.bottom
        anchors.top: root.vertical || !root.bottom
        anchors.bottom: !root.vertical && root.bottom

        implicitWidth: background.width + shoulder * 2
        implicitHeight: background.fullHeight + 24

        mask: Region {
            item: background
        }

        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0
        margins {
            left: root.vertical ? Appearance.sizes.verticalBarWidth : Math.max(8, Math.min((screen?.width ?? 0) - implicitWidth - 8, origin.x - implicitWidth / 2))
            top: root.vertical ? origin.y - implicitHeight / 2 : Appearance.sizes.barHeight
            right: Appearance.sizes.verticalBarWidth
            bottom: Appearance.sizes.barHeight
        }
        WlrLayershell.namespace: "quickshell:notch"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.keyboard && (root.pointerInside || root.busy) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        Rectangle {
            id: background
            readonly property real fullHeight: root.contentItem.implicitHeight + 32
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.contentItem.implicitWidth + 40
            height: 0
            clip: true
            color: Appearance.colors.colNotch
            bottomLeftRadius: Math.min(24, height / 2)
            bottomRightRadius: bottomLeftRadius

            HoverHandler {
                onHoveredChanged: root.pointerInside = hovered
            }
            Component.onDestruction: root.pointerInside = false

            states: State {
                name: "open"
                when: root.shown && background.visible
                PropertyChanges {
                    background.height: background.fullHeight
                    holder.opacity: 1
                    holder.scale: 1
                }
            }
            transitions: [
                Transition {
                    to: "open"
                    NumberAnimation {
                        target: background
                        property: "height"
                        duration: 420
                        easing.type: Easing.OutBack
                        easing.overshoot: 0.8
                    }
                    NumberAnimation {
                        target: holder
                        properties: "opacity,scale"
                        duration: 350
                        easing.type: Easing.OutCubic
                    }
                },
                Transition {
                    from: "open"
                    SequentialAnimation {
                        ParallelAnimation {
                            NumberAnimation {
                                target: background
                                property: "height"
                                duration: 300
                                easing.type: Easing.OutQuart
                            }
                            NumberAnimation {
                                target: holder
                                properties: "opacity,scale"
                                duration: 120
                            }
                        }
                        ScriptAction {
                            script: if (!root.shown) root.active = false
                        }
                    }
                }
            ]

            Item {
                id: holder
                anchors.horizontalCenter: parent.horizontalCenter
                y: 14
                width: root.contentItem.implicitWidth
                height: root.contentItem.implicitHeight
                opacity: 0
                scale: 0.8
                transformOrigin: Item.Top
                children: [root.contentItem]
            }
        }
        RoundCorner {
            visible: !root.vertical && !root.bottom
            anchors.right: background.left
            implicitSize: Math.min(popupWindow.shoulder, background.height / 3)
            color: background.color
            corner: RoundCorner.CornerEnum.TopRight
        }
        RoundCorner {
            visible: !root.vertical && !root.bottom
            anchors.left: background.right
            implicitSize: Math.min(popupWindow.shoulder, background.height / 3)
            color: background.color
            corner: RoundCorner.CornerEnum.TopLeft
        }
    }
}
