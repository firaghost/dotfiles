pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common
import qs
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Wayland

/**
 * Provides extra features not in Quickshell.Services.Notifications:
 *  - Persistent storage
 *  - Popup notifications, with timeout
 *  - Notification groups by app
 */
Singleton {
	id: root
    component Notif: QtObject {
        id: wrapper
        required property int notificationId // Could just be `id` but it conflicts with the default prop in QtObject
        property Notification notification
        property list<var> actions: notification?.actions.map((action) => ({
            "identifier": action.identifier,
            "text": action.text,
        })) ?? []
        property bool popup: false
        property bool isTransient: notification?.hints.transient ?? false
        property string appIcon: notification?.appIcon ?? ""
        property string appName: notification?.appName ?? ""
        property string body: notification?.body ?? ""
        property string image: notification?.image ?? ""
        property string summary: notification?.summary ?? ""
        property bool canReply: notification?.hasInlineReply ?? false
        property bool isChat: false // Can be (or could once be) answered; grouped by person
        property bool answered: false // Dealt with; stays as part of the conversation until cleared
        property string desktopEntry: notification?.desktopEntry ?? ""
        property string sentReply: "" // Your answer to this message
        property double time
        property string urgency: notification?.urgency.toString() ?? "normal"
        property Timer timer

        onNotificationChanged: {
            if (notification !== null || answered) return;
            // The app withdrew it (read elsewhere). Ongoing conversations keep their messages
            if (root.ongoing(notificationId)) root.settle([wrapper]);
            else root.discardNotification(notificationId);
        }
    }

    function notifToJSON(notif) {
        return {
            "notificationId": notif.notificationId,
            "actions": notif.actions,
            "appIcon": notif.appIcon,
            "appName": notif.appName,
            "body": notif.body,
            "image": notif.image,
            "summary": notif.summary,
            "time": notif.time,
            "urgency": notif.urgency,
            "isChat": notif.isChat,
            "answered": notif.answered,
            "sentReply": notif.sentReply,
            "desktopEntry": notif.desktopEntry,
        }
    }
    function notifToString(notif) {
        return JSON.stringify(notifToJSON(notif), null, 2);
    }

    component NotifTimer: Timer {
        required property int notificationId
        interval: 7000
        running: true
        onTriggered: () => {
            const index = root.list.findIndex((notif) => notif.notificationId === notificationId);
            const notifObject = root.list[index];
            print("[Notifications] Notification timer triggered for ID: " + notificationId + ", transient: " + notifObject?.isTransient);
            if (notifObject?.isTransient && !root.isReplying(notificationId)) root.discardNotification(notificationId);
            else root.timeoutNotification(notificationId);
            destroy()
        }
    }

    property bool silent: false
    onSilentChanged: if (Persistent.ready) Persistent.states.notifications.silent = silent
    function restoreSilent() {
        if (Persistent.ready) root.silent = Persistent.states.notifications.silent;
    }
    Connections {
        target: Persistent
        function onReadyChanged() {
            root.restoreSilent();
        }
    }
    property int replyingId: -1 // Notification whose reply box is in use; it must not time out
    property int unread: 0
    property var filePath: Directories.notificationsPath
    property list<Notif> list: []
    property var popupList: list.filter((notif) => notif.popup);
    property bool popupInhibited: (GlobalStates?.sidebarRightOpen ?? false) || silent
    Component {
        id: notifComponent
        Notif {}
    }
    Component {
        id: sentTimerComponent
        Timer {
            required property int notificationId
            interval: 1800
            running: true
            onTriggered: {
                // Close the popup; the conversation stays in the sidebar
                root.conversation(notificationId).filter(notif => notif.answered).forEach(notif => root.timeoutNotification(notif.notificationId));
                destroy();
            }
        }
    }
    Component {
        id: notifTimerComponent
        NotifTimer {}
    }
    Connections {
        target: GlobalStates
        function onSidebarRightOpenChanged() {
            if (!GlobalStates.sidebarRightOpen) root.stopReplying();
        }
    }

    // Messages from one person form their own group, everything else is grouped by app
    function groupKey(notif) {
        return notif.isChat ? `${notif.appName}\n${notif.summary}` : notif.appName;
    }
    function conversation(id) {
        const target = root.list.find(notif => notif.notificationId === id);
        if (!target) return [];
        return target.isChat ? root.list.filter(notif => root.groupKey(notif) === root.groupKey(target)) : [target];
    }
    function isReplying(id) {
        return root.replyingId !== -1 && root.conversation(root.replyingId).some(notif => notif.notificationId === id);
    }
    function ongoing(id) { // You have written in it
        return root.conversation(id).some(notif => notif.sentReply !== "");
    }
    function settle(notifs) {
        notifs.forEach(notif => {
            notif.answered = true;
            root.cancelTimeout(notif.notificationId);
        });
        notifFileView.setText(stringifyList(root.list));
    }

    function stringifyList(list) {
        return JSON.stringify(list.map((notif) => notifToJSON(notif)), null, 2);
    }
    
    function appNameListForGroups(groups) {
        return Object.keys(groups).sort((a, b) => {
            // Sort by time, descending
            return groups[b].time - groups[a].time;
        });
    }

    function groupsForList(list) {
        const groups = {};
        list.forEach((notif) => {
            const key = groupKey(notif);
            if (!groups[key]) {
                groups[key] = {
                    appName: notif.appName,
                    appIcon: notif.appIcon,
                    notifications: [],
                    time: 0
                };
            }
            groups[key].notifications.push(notif);
            // Always set to the latest time in the group
            groups[key].time = Math.max(groups[key].time, notif.time);
        });
        return groups;
    }

    property var groupsByAppName: groupsForList(root.list)
    property var popupGroupsByAppName: groupsForList(root.popupList)
    property list<string> appNameList: appNameListForGroups(root.groupsByAppName)
    property list<string> popupAppNameList: appNameListForGroups(root.popupGroupsByAppName)

    // Quickshell's notification IDs starts at 1 on each run, while saved notifications
    // can already contain higher IDs. This is for avoiding id collisions
    property int idOffset
    signal initDone();
    signal notify(notification: var);
    signal discard(id: int);
    signal discardAll();
    signal timeout(id: var);

    // A notification brought back from disk (after a restart) has lost its app, so the app can no longer
    // withdraw it when you read it there. Switching to the app's window counts as reading those
    Connections {
        target: ToplevelManager
        function onActiveToplevelChanged() {
            const app = (ToplevelManager.activeToplevel?.appId ?? "").toLowerCase();
            if (app === "") return;
            root.list.filter(notif => notif.notification === null && [notif.desktopEntry, notif.appName].some(name => name.toLowerCase() === app))
                .forEach(notif => root.discardNotification(notif.notificationId));
        }
    }

	NotificationServer {
        id: notifServer
        // actionIconsSupported: true
        actionsSupported: true
        bodyHyperlinksSupported: true
        bodyImagesSupported: true
        bodyMarkupSupported: true
        bodySupported: true
        imageSupported: true
        inlineReplySupported: true
        keepOnReload: false
        persistenceSupported: true

        onNotification: (notification) => {
            notification.tracked = true
            const newNotifObject = notifComponent.createObject(root, {
                "notificationId": notification.id + root.idOffset,
                "notification": notification,
                "time": Date.now(),
                "isChat": notification.hasInlineReply,
            });
            if (newNotifObject.isChat) { // The message must outlive the app's notification
                for (const key of ["appIcon", "appName", "body", "desktopEntry", "image", "summary"]) newNotifObject[key] = newNotifObject[key];
            }
			root.list = [...root.list, newNotifObject];

            // Popup
            if (!root.popupInhibited) {
                newNotifObject.popup = true;
                if (notification.expireTimeout != 0) {
                    newNotifObject.timer = notifTimerComponent.createObject(root, {
                        "notificationId": newNotifObject.notificationId,
                        "interval": notification.expireTimeout < 0 ? (Config?.options.notifications.timeout ?? 7000) : notification.expireTimeout,
                    });
                }
                root.unread++;
            }
            root.notify(newNotifObject);
            // console.log(notifToString(newNotifObject));
            notifFileView.setText(stringifyList(root.list));
        }
    }

    function markAllRead() {
        root.unread = 0;
    }

    function sendReply(id, text) {
        if (text.trim().length === 0) return;
        const notif = root.list.find(notif => notif.notificationId === id);
        if (!notif?.notification) return;
        notif.sentReply = text.trim();
        root.settle(root.conversation(id)); // Before sending: the app may withdraw all of it right away
        if (root.replyingId === id) root.replyingId = -1;
        sentTimerComponent.createObject(root, { "notificationId": id });
        notif.notification.sendInlineReply(notif.sentReply);
    }

    function stopReplying() {
        const id = root.replyingId;
        if (id === -1) return;
        root.replyingId = -1;
        root.conversation(id).forEach(notif => root.timeoutNotification(notif.notificationId));
    }

    function discardNotification(id) {
        if (id === root.replyingId) root.replyingId = -1;
        console.log("[Notifications] Discarding notification with ID: " + id);
        const index = root.list.findIndex((notif) => notif.notificationId === id);
        const notifServerIndex = notifServer.trackedNotifications.values.findIndex((notif) => notif.id + root.idOffset === id);
        if (index !== -1) {
            root.list.splice(index, 1);
            notifFileView.setText(stringifyList(root.list));
            triggerListChange()
        }
        if (notifServerIndex !== -1) {
            notifServer.trackedNotifications.values[notifServerIndex].dismiss()
        }
        root.discard(id); // Emit signal
    }

    function discardAllNotifications() {
        root.replyingId = -1;
        root.list = []
        triggerListChange()
        notifFileView.setText(stringifyList(root.list));
        notifServer.trackedNotifications.values.forEach((notif) => {
            notif.dismiss()
        })
        root.discardAll();
    }

    function cancelTimeout(id) {
        const index = root.list.findIndex((notif) => notif.notificationId === id);
        if (root.list[index] != null)
            root.list[index].timer?.stop();
    }

    function timeoutNotification(id) {
        if (root.isReplying(id)) return;
        const index = root.list.findIndex((notif) => notif.notificationId === id);
        if (root.list[index] != null)
            root.list[index].popup = false;
        root.timeout(id);
    }

    function timeoutAll() {
        root.popupList.forEach((notif) => {
            root.timeout(notif.notificationId);
        })
        root.popupList.forEach((notif) => {
            notif.popup = false;
        });
    }

    function attemptInvokeAction(id, notifIdentifier) {
        console.log("[Notifications] Attempting to invoke action with identifier: " + notifIdentifier + " for notification ID: " + id);
        const notifServerIndex = notifServer.trackedNotifications.values.findIndex((notif) => notif.id + root.idOffset === id);
        console.log("Notification server index: " + notifServerIndex);
        if (notifServerIndex !== -1) {
            const notifServerNotif = notifServer.trackedNotifications.values[notifServerIndex];
            const action = notifServerNotif.actions.find((action) => action.identifier === notifIdentifier);
            // console.log("Action found: " + JSON.stringify(action));
            action.invoke()
        } 
        else {
            console.log("Notification not found in server: " + id)
        }
        root.discardNotification(id);
    }

    // "Open" or "Mark as read" on a conversation. Ongoing ones stay, others are done
    function invokeForConversation(id, notifIdentifier) {
        const messages = root.conversation(id);
        if (!root.ongoing(id)) {
            root.attemptInvokeAction(id, notifIdentifier);
            messages.forEach(notif => root.discardNotification(notif.notificationId));
            return;
        }
        const action = messages.find(notif => notif.notificationId === id).notification?.actions.find(a => a.identifier === notifIdentifier);
        root.settle(messages);
        messages.forEach(notif => notif.popup = false);
        action?.invoke();
    }

    function triggerListChange() {
        root.list = root.list.slice(0)
    }

    function refresh() {
        notifFileView.reload()
    }

    Component.onCompleted: {
        restoreSilent()
        refresh()
    }

    FileView {
        id: notifFileView
        path: Qt.resolvedUrl(filePath)
        onLoaded: {
            const fileContents = notifFileView.text()
            root.list = JSON.parse(fileContents).map((notif) => {
                return notifComponent.createObject(root, {
                    "notificationId": notif.notificationId,
                    "actions": [], // Notification actions are meaningless if they're not tracked by the server or the sender is dead
                    "appIcon": notif.appIcon,
                    "appName": notif.appName,
                    "body": notif.body,
                    "image": notif.image.startsWith("image://qsimage") ? "" : notif.image, // Those die with the shell
                    "summary": notif.summary,
                    "time": notif.time,
                    "urgency": notif.urgency,
                    "isChat": notif.isChat ?? false,
                    "answered": notif.answered ?? false,
                    "sentReply": notif.sentReply ?? "",
                    "desktopEntry": notif.desktopEntry ?? "",
                });
            });
            // Find largest notificationId
            let maxId = 0
            root.list.forEach((notif) => {
                maxId = Math.max(maxId, notif.notificationId)
            })

            console.log("[Notifications] File loaded")
            root.idOffset = maxId
            root.initDone()
        }
        onLoadFailed: (error) => {
            if(error == FileViewError.FileNotFound) {
                console.log("[Notifications] File not found, creating new file.")
                root.list = []
                notifFileView.setText(stringifyList(root.list));
            } else {
                console.log("[Notifications] Error loading file: " + error)
            }
        }
    }
}
