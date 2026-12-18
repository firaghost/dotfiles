import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications

/**
 * A group of notifications from the same app.
 * Similar to Android's notifications
 */
MouseArea { // Notification group area
    id: root
    property var notificationGroup
    property var notifications: notificationGroup?.notifications ?? []
    property int notificationCount: notifications.length
    property bool multipleNotifications: notificationCount > 1
    property bool expanded: false
    property bool popup: false
    property real padding: 12
    readonly property bool chat: notifications[0]?.isChat ?? false // One conversation: bubbles, oldest first, one reply field
    readonly property bool concealed: !expanded && notifications[0]?.urgency != NotificationUrgency.Critical
    readonly property var target: notifications.slice().reverse().find(n => n.canReply && !n.answered) ?? null // The message a reply goes to
    readonly property bool replying: target !== null && Notifications.isReplying(target.notificationId)
    implicitHeight: background.implicitHeight

    property real dragConfirmThreshold: 70 // Drag further to discard notification
    property real dismissOvershoot: 20 // Account for gaps and bouncy animations
    property var qmlParent: root?.parent?.parent // There's something between this and the parent ListView
    property var parentDragIndex: qmlParent?.dragIndex
    property var parentDragDistance: qmlParent?.dragDistance
    property var dragIndexDiff: Math.abs(parentDragIndex - index)
    property real xOffset: dragIndexDiff == 0 ? parentDragDistance : 
        Math.abs(parentDragDistance) > dragConfirmThreshold ? 0 :
        dragIndexDiff == 1 ? (parentDragDistance * 0.3) :
        dragIndexDiff == 2 ? (parentDragDistance * 0.1) : 0

    function destroyWithAnimation(left = false) {
        root.qmlParent.resetDrag()
        background.anchors.leftMargin = background.anchors.leftMargin; // Break binding
        destroyAnimation.left = left;
        destroyAnimation.running = true;
    }

    function startReply() {
        Notifications.replyingId = root.target.notificationId;
        if (!root.expanded) root.toggleExpanded();
    }
    onTargetChanged: {
        if (target && replying) Notifications.replyingId = target.notificationId; // A newer message came in while typing
        notificationsColumn.showNewest();
    }
    onHeightChanged: { // Keep the reply field in view while the card grows
        const view = ListView.view;
        if (view && replyField.activeFocus && y + height > view.contentY + view.height)
            view.contentY = y + height - view.height;
    }

    hoverEnabled: true
    onContainsMouseChanged: {
        if (!root.popup) return;
        if (root.containsMouse) root.notifications.forEach(notif => {
            Notifications.cancelTimeout(notif.notificationId);
        });
        else root.notifications.forEach(notif => {
            Notifications.timeoutNotification(notif.notificationId);
        });
    }

    SequentialAnimation { // Drag finish animation
        id: destroyAnimation
        property bool left: true
        running: false

        NumberAnimation {
            target: background.anchors
            property: "leftMargin"
            to: (root.width + root.dismissOvershoot) * (destroyAnimation.left ? -1 : 1)
            duration: Appearance.animation.elementMove.duration
            easing.type: Appearance.animation.elementMove.type
            easing.bezierCurve: Appearance.animation.elementMove.bezierCurve
        }
        onFinished: () => {
            root.notifications.forEach((notif) => {
                Qt.callLater(() => {
                    Notifications.discardNotification(notif.notificationId);
                });
            });
        }
    }

    function toggleExpanded() {
        if (expanded) implicitHeightAnim.enabled = true;
        else implicitHeightAnim.enabled = false;
        root.expanded = !root.expanded;
    }

    Connections { // Hide the messages again once the sidebar closes
        target: GlobalStates
        function onSidebarRightOpenChanged() {
            if (!GlobalStates.sidebarRightOpen && root.expanded) root.toggleExpanded();
        }
    }

    DragManager { // Drag manager
        id: dragManager
        anchors.fill: parent
        interactive: !expanded
        automaticallyReset: false
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

        onPressed: {
            if (mouse.button === Qt.RightButton) 
                root.toggleExpanded();
        }

        onClicked: (mouse) => {
            if (mouse.button === Qt.MiddleButton) 
                root.destroyWithAnimation();
            else if (mouse.button === Qt.LeftButton && Math.abs(mouse.x - dragManager.startX) < 5) {
                // Click opens the app if it supports that, otherwise shows the full text
                const notif = root.notifications[0];
                if (!root.popup && !root.expanded && root.target)
                    root.startReply();
                else if ((root.popup || root.expanded) && !root.multipleNotifications && notif?.actions.some(a => a.identifier === "default"))
                    Notifications.attemptInvokeAction(notif.notificationId, "default");
                else
                    root.toggleExpanded();
            }
        }

        onDraggingChanged: () => {
            if (dragging) {
                root.qmlParent.dragIndex = root.index ?? root.parent.children.indexOf(root);
            }
        }

        onDragDiffXChanged: () => {
            root.qmlParent.dragDistance = dragDiffX;
        }

        onDragReleased: (diffX, diffY) => {
            if (Math.abs(diffX) > root.dragConfirmThreshold)
                root.destroyWithAnimation(diffX < 0);
            else 
                dragManager.resetDrag();
        }
    }

    Rectangle { // Background of the notification
        id: background
        anchors.left: parent.left
        width: parent.width
        color: popup ? Appearance.colors.colLayer1 : Appearance.colors.colLayer2
        radius: Appearance.rounding.normal
        anchors.leftMargin: root.xOffset

        Behavior on anchors.leftMargin {
            enabled: !dragManager.dragging
            NumberAnimation {
                duration: Appearance.animation.elementMove.duration
                easing.type: Appearance.animation.elementMove.type
                easing.bezierCurve: Appearance.animationCurves.expressiveFastSpatial
            }
        }
        
        clip: true
        implicitHeight: root.expanded ? 
            row.implicitHeight + padding * 2 :
            Math.min((root.multipleNotifications ? 84 : 114) + (quickActions.visible ? quickActions.implicitHeight + 6 : 0), row.implicitHeight + padding * 2)

        Behavior on implicitHeight {
            id: implicitHeightAnim
            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
        }

        RowLayout { // Left column for icon, right column for content
            id: row
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: root.padding
            spacing: 10

            NotificationAppIcon { // Icons
                Layout.alignment: Qt.AlignTop
                Layout.fillWidth: false
                image: root.multipleNotifications && !root.chat ? "" : root.notifications[root.notificationCount - 1]?.image ?? ""
                appIcon: root.notificationGroup?.appIcon || (root.chat ? root.notifications[root.notificationCount - 1]?.desktopEntry ?? "" : "")
                summary: root.notificationGroup?.notifications[root.notificationCount - 1]?.summary
                urgency: root.notifications.some(n => n.urgency === NotificationUrgency.Critical.toString()) ? 
                    NotificationUrgency.Critical : NotificationUrgency.Normal
            }

            ColumnLayout { // Content
                Layout.fillWidth: true
                spacing: expanded && !root.chat ? (root.multipleNotifications ? 
                    (notificationGroup?.notifications[root.notificationCount - 1].image != "") ? 35 : 
                    5 : 0) : 0
                // spacing: 00
                Behavior on spacing {
                    animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                }

                Item { // App name (or summary when there's only 1 notif) and time
                    id: topRow
                    // spacing: 0
                    Layout.fillWidth: true
                    property real fontSize: Appearance.font.pixelSize.smaller
                    property bool showAppName: !root.chat && (root.multipleNotifications || root.concealed)
                    implicitHeight: Math.max(topTextRow.implicitHeight, expandButton.implicitHeight)

                    RowLayout {
                        id: topTextRow
                        anchors.left: parent.left
                        anchors.right: expandButton.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 5
                        StyledText {
                            id: appName
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                            text: (topRow.showAppName ?
                                notificationGroup?.appName :
                                notificationGroup?.notifications[0]?.summary) || ""
                            font.pixelSize: topRow.showAppName ?
                                topRow.fontSize :
                                Appearance.font.pixelSize.small
                            font.weight: topRow.showAppName ? Font.Normal : Font.DemiBold
                            color: topRow.showAppName ?
                                Appearance.colors.colSubtext :
                                Appearance.colors.colOnLayer2
                        }
                        StyledText {
                            id: timeText
                            // Layout.fillWidth: true
                            Layout.rightMargin: 10
                            horizontalAlignment: Text.AlignLeft
                            text: (topRow.showAppName || !notificationGroup?.appName ? "" : notificationGroup.appName + " • ") +
                                NotificationUtils.getFriendlyNotifTimeString(notificationGroup?.time)
                            font.pixelSize: topRow.fontSize
                            color: Appearance.colors.colSubtext
                        }
                    }
                    NotificationGroupExpandButton {
                        id: expandButton
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        count: root.notificationCount
                        expanded: root.expanded
                        fontSize: topRow.fontSize
                        onClicked: { root.toggleExpanded() }
                        altAction: () => { root.toggleExpanded() }

                        StyledToolTip {
                            text: Translation.tr("Tip: right-clicking a group\nalso expands it")
                        }
                    }
                }

                StyledListView { // Notification body (expanded)
                    id: notificationsColumn
                    readonly property bool thread: root.chat && root.expanded
                    implicitHeight: thread ? Math.min(contentHeight, 340) : contentHeight
                    cacheBuffer: thread ? 2000 : 320
                    clip: interactive
                    // Long conversations scroll inside the card, starting at the newest message
                    function showNewest() {
                        if (!thread) return;
                        stickToEnd.restart();
                        positionViewAtEnd();
                    }
                    onCountChanged: showNewest()
                    onThreadChanged: showNewest()
                    onContentHeightChanged: if (stickToEnd.running) positionViewAtEnd()
                    onHeightChanged: if (stickToEnd.running) positionViewAtEnd()
                    Timer { // While bubbles are still growing into place
                        id: stickToEnd
                        interval: 800
                        onTriggered: notificationsColumn.positionViewAtEnd()
                    }
                    Layout.fillWidth: true
                    spacing: expanded ? 5 : 3
                    interactive: thread && contentHeight > 340
                    Behavior on spacing {
                        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                    }
                    model: ScriptModel {
                        values: root.chat ? root.notifications.slice(root.expanded ? 0 : -1) :
                            root.expanded ? root.notifications.slice().reverse() : 
                            root.notifications.slice(-1)
                    }
                    delegate: NotificationItem {
                        required property int index
                        required property var modelData
                        notificationObject: modelData
                        expanded: root.expanded
                        onlyNotification: root.notificationCount === 1 || root.chat
                        showSent: index === root.notificationCount - 1
                        previewLines: root.multipleNotifications ? 1 : 3
                        visible: root.expanded || (index < 2)
                        anchors.left: parent?.left
                        anchors.right: parent?.right
                    }
                }

                ToolbarTextField { // Reply field with the send button inside
                    id: replyField
                    readonly property bool wanted: root.expanded && root.replying
                    readonly property bool ready: text.trim().length > 0
                    visible: root.expanded && root.target !== null
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.topMargin: 4
                    implicitHeight: 38
                    leftPadding: 16
                    rightPadding: 42
                    placeholderText: root.target?.notification?.inlineReplyPlaceholder || Translation.tr("Message %1").arg(root.target?.summary ?? "")
                    background: Rectangle {
                        radius: height / 2
                        color: ColorUtils.transparentize(Appearance.colors.colOnLayer1, replyField.activeFocus ? 0.88 : 0.93)
                        border.width: 1
                        border.color: ColorUtils.transparentize(replyField.activeFocus ? Appearance.colors.colPrimary : Appearance.colors.colOnLayer1, replyField.activeFocus ? 0.4 : 0.85)
                    }
                    onWantedChanged: if (wanted) forceActiveFocus()
                    Component.onCompleted: if (wanted) forceActiveFocus()
                    onPressed: root.startReply()
                    onAccepted: {
                        if (!ready) return;
                        const reply = text;
                        clear();
                        Notifications.sendReply(root.target.notificationId, reply);
                    }
                    Keys.onEscapePressed: {
                        focus = false;
                        Notifications.stopReplying();
                    }

                    RippleButton {
                        anchors.right: parent.right
                        anchors.rightMargin: 5
                        anchors.verticalCenter: parent.verticalCenter
                        implicitWidth: 28
                        implicitHeight: 28
                        buttonRadius: 14
                        toggled: true
                        enabled: replyField.ready
                        scale: replyField.ready ? 1 : 0
                        onClicked: replyField.accepted()
                        Accessible.name: Translation.tr("Send")
                        Behavior on scale {
                            NumberAnimation {
                                duration: 220
                                easing.type: Easing.OutBack
                            }
                        }
                        contentItem: Item {
                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "arrow_upward"
                                iconSize: 18
                                color: Appearance.colors.colOnPrimary
                            }
                        }
                    }
                }

                StyledText {
                    visible: root.chat && root.expanded && root.target === null
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    wrapMode: Text.Wrap
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: Appearance.colors.colSubtext
                    text: Translation.tr("You can reply here again when %1 writes back").arg(root.notifications[0]?.summary ?? "") // Apps accept one reply per message
                }

                Row {
                    id: quickActions
                    readonly property var app: root.target === null && root.chat && DesktopEntries.applications.values.length > 0 ? DesktopEntries.heuristicLookup(root.notifications[root.notificationCount - 1]?.desktopEntry || root.notificationGroup?.appName || "") : null
                    visible: root.target !== null || (root.chat && root.expanded)
                    Layout.topMargin: 6
                    spacing: 6
                    QuickAction {
                        buttonText: Translation.tr("Reply")
                        visible: !root.expanded
                        toggled: true
                        onClicked: root.startReply()
                    }
                    Repeater {
                        model: root.target?.actions.filter(a => a.identifier !== "inline-reply" && (root.expanded || a.identifier !== "default")) ?? []
                        QuickAction {
                            required property var modelData
                            buttonText: modelData.identifier === "default" ? Translation.tr("Open") : modelData.text
                            onClicked: Notifications.invokeForConversation(root.target.notificationId, modelData.identifier)
                        }
                    }
                    QuickAction {
                        visible: quickActions.app !== null && quickActions.app !== undefined
                        buttonText: Translation.tr("Open %1").arg(quickActions.app?.name ?? "")
                        onClicked: {
                            quickActions.app.execute();
                            GlobalStates.sidebarRightOpen = false;
                        }
                    }
                    QuickAction {
                        visible: root.expanded && root.chat
                        buttonText: Translation.tr("Clear")
                        onClicked: root.destroyWithAnimation()
                    }
                }

            }
        }
    }

    component QuickAction: RippleButton {
        id: quickAction
        implicitHeight: 28
        implicitWidth: quickActionText.implicitWidth + 26
        buttonRadius: 14
        colBackground: ColorUtils.transparentize(Appearance.colors.colOnLayer1, 0.88)
        contentItem: Item {
            StyledText {
                id: quickActionText
                anchors.centerIn: parent
                text: quickAction.buttonText
                font.pixelSize: Appearance.font.pixelSize.smaller
                font.weight: Font.DemiBold
                color: quickAction.toggled ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer1
            }
        }
    }
}
