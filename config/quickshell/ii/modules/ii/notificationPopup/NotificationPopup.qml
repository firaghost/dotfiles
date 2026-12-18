import qs
import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: notificationPopup

    PanelWindow {
        id: root
        visible: !GlobalStates.notch && (Notifications.popupList.length > 0) && !GlobalStates.screenLocked && !GlobalStates.sidebarRightOpen
        readonly property real padding: 8
        readonly property real curve: Appearance.rounding.screenRounding
        screen: Quickshell.screens.find(s => Config.options.notifications.monitor.enable ? s.name === Config.options.notifications.monitor.name : s.name === Hyprland.focusedMonitor?.name) ?? null

        WlrLayershell.namespace: "quickshell:notificationPopup"
        WlrLayershell.layer: WlrLayer.Overlay
        exclusiveZone: 0

        // Takes the keyboard only while a reply is being written
        readonly property bool replying: visible && Notifications.replyingId !== -1
        WlrLayershell.keyboardFocus: replying ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        onReplyingChanged: {
            if (replying) GlobalFocusGrab.addDismissable(root);
            else GlobalFocusGrab.removeDismissable(root);
        }
        Connections {
            target: GlobalFocusGrab
            function onDismissed() {
                Notifications.stopReplying();
            }
        }

        anchors {
            top: true
            right: true
            bottom: true
        }

        mask: Region {
            item: panelBackground
        }

        color: "transparent"
        implicitWidth: Appearance.sizes.notificationPopupWidth + Appearance.sizes.frameThickness + curve

        // Grows out of the bar and the screen frame
        Rectangle {
            id: panelBackground
            anchors {
                top: parent.top
                right: parent.right
                rightMargin: Appearance.sizes.frameThickness
            }
            width: Appearance.sizes.notificationPopupWidth
            height: Math.min(listview.contentHeight + root.padding * 2, parent.height - root.curve * 2)
            color: Appearance.colors.colLayer0
            bottomLeftRadius: root.curve

            Behavior on height {
                animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
            }
        }
        RoundCorner {
            anchors.right: panelBackground.left
            implicitSize: root.curve
            color: panelBackground.color
            corner: RoundCorner.CornerEnum.TopRight
        }
        RoundCorner {
            anchors.right: panelBackground.right
            anchors.top: panelBackground.bottom
            implicitSize: root.curve
            color: panelBackground.color
            corner: RoundCorner.CornerEnum.TopRight
        }

        NotificationListView {
            id: listview
            anchors {
                top: parent.top
                bottom: parent.bottom
                left: panelBackground.left
                right: panelBackground.right
                margins: root.padding
            }
            clip: true
            popup: true
        }
    }
}
