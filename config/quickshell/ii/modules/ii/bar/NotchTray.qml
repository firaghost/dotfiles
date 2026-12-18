pragma ComponentBehavior: Bound
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import Quickshell
import Quickshell.Services.SystemTray

// Apps running in the background: click to open, right-click for their menu
Row {
    id: root
    signal menuOpened(var window)
    signal menuClosed()
    property bool showAll: false
    readonly property int most: 6
    // Some apps (Telegram) sign up again under a new connection now and then; keep only the newest of each
    readonly property var apps: SystemTray.items.values.filter((item, i, all) => !all.slice(i + 1).some(later => (later.id || later.title) === (item.id || item.title)))
    readonly property var shown: showAll ? apps : apps.slice(0, most)
    spacing: 4

    function waiting(item: var): int { // Its notifications in the centre
        const name = `${item.title || item.id}`.toLowerCase().replace(/[^a-z]/g, "").slice(0, 6);
        if (name.length < 3) return 0;
        return Notifications.list.filter(n => `${n.appName}${n.desktopEntry}`.toLowerCase().replace(/[^a-z]/g, "").includes(name)).length;
    }

    Repeater {
        model: ScriptModel {
            values: root.shown
        }
        Rectangle {
            id: app
            required property SystemTrayItem modelData
            readonly property int count: root.waiting(modelData)
            width: 28
            height: 28
            radius: 14
            color: trayItem.containsMouse ? "#38FFFFFF" : "#1AFFFFFF"
            SysTrayItem {
                id: trayItem
                anchors.fill: parent
                item: app.modelData
                padding: 6
                pinnable: false
                monochrome: false
                cursorShape: Qt.PointingHandCursor
                onMenuOpened: window => root.menuOpened(window)
                onMenuClosed: root.menuClosed()
            }
            Rectangle { // How many of its messages are waiting
                visible: app.count > 0
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.rightMargin: -3
                anchors.topMargin: -3
                width: Math.max(16, countText.implicitWidth + 8)
                height: 16
                radius: 8
                color: "#FF453A"
                StyledText {
                    id: countText
                    anchors.centerIn: parent
                    text: app.count > 99 ? "99+" : app.count
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    color: "white"
                }
            }
        }
    }
    RippleButton { // The rest, on request
        visible: root.apps.length > root.most
        implicitWidth: 28
        implicitHeight: 28
        buttonRadius: 14
        colBackground: "#1AFFFFFF"
        Accessible.name: root.showAll ? Translation.tr("Fewer apps") : Translation.tr("%1 more apps").arg(root.apps.length - root.most)
        onClicked: root.showAll = !root.showAll
        contentItem: StyledText {
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: root.showAll ? "‹" : `+${root.apps.length - root.most}`
            font.pixelSize: Appearance.font.pixelSize.smaller
            font.weight: Font.DemiBold
            color: "white"
        }
    }
}
