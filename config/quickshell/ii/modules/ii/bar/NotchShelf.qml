pragma ComponentBehavior: Bound
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

// Shelf page: files parked here to drag elsewhere later, and the screen tools
Column {
    id: root
    property bool dropping: false
    readonly property var files: Persistent.states.shelf.files
    signal leave(var action) // Close the notch first, so it is not in the picture
    spacing: 10
    topPadding: 4
    bottomPadding: 6

    Rectangle {
        width: parent.width
        height: 112
        radius: 18
        color: root.dropping ? ColorUtils.transparentize(Appearance.colors.colPrimary, 0.8) : Appearance.colors.colLayer1
        border.width: root.dropping ? 2 : 0
        border.color: Appearance.colors.colPrimary

        Column {
            visible: root.files.length === 0
            anchors.centerIn: parent
            spacing: 4
            MaterialSymbol {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "place_item"
                iconSize: 28
                color: root.dropping ? Appearance.colors.colPrimary : Appearance.colors.colSubtext
            }
            StyledText {
                text: root.dropping ? Translation.tr("Let go to keep it here") : Translation.tr("Drag files onto the notch to keep them at hand")
                color: Appearance.colors.colSubtext
            }
        }
        ListView {
            anchors.fill: parent
            anchors.margins: 10
            orientation: ListView.Horizontal
            spacing: 8
            clip: true
            model: root.files
            delegate: Item {
                id: file
                required property string modelData
                readonly property string name: decodeURIComponent(modelData.split("/").pop())
                width: 84
                height: ListView.view.height
                Drag.active: dragArea.drag.active
                Drag.dragType: Drag.Automatic
                Drag.supportedActions: Qt.CopyAction
                Drag.mimeData: ({ "text/uri-list": modelData + "\r\n" })

                ClippingRectangle {
                    id: tile
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 66
                    height: 66
                    radius: 12
                    color: Appearance.colors.colLayer2
                    scale: dragArea.pressed ? 0.94 : 1
                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: /\.(mp4|mkv|webm|mov)$/i.test(file.name) ? "movie" : /\.(mp3|flac|ogg|wav|m4a)$/i.test(file.name) ? "music_note" : /\.pdf$/i.test(file.name) ? "picture_as_pdf" : /\.(zip|tar|gz|zst|rar|7z)$/i.test(file.name) ? "folder_zip" : /\./.test(file.name) ? "description" : "folder"
                        iconSize: 30
                        color: Appearance.colors.colPrimary
                    }
                    Image {
                        anchors.fill: parent
                        visible: status === Image.Ready
                        source: /\.(png|jpe?g|webp|gif|svg|avif)$/i.test(file.name) ? file.modelData : ""
                        asynchronous: true
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.width: 132
                    }
                }
                StyledText {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideMiddle
                    text: file.name
                    font.pixelSize: Appearance.font.pixelSize.smallest
                    color: Appearance.colors.colOnLayer1
                }
                MouseArea {
                    id: dragArea
                    property Item ghost: Item {}
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    drag.target: ghost
                    onClicked: Quickshell.execDetached(["xdg-open", file.modelData])
                }
                RippleButton {
                    visible: dragArea.containsMouse || hovered
                    anchors.right: tile.right
                    anchors.top: tile.top
                    anchors.margins: -4
                    implicitWidth: 22
                    implicitHeight: 22
                    buttonRadius: 11
                    colBackground: Appearance.colors.colLayer3
                    Accessible.name: Translation.tr("Take %1 off the shelf").arg(file.name)
                    onClicked: Persistent.states.shelf.files = root.files.filter(f => f !== file.modelData)
                    contentItem: Item {
                        MaterialSymbol {
                            anchors.centerIn: parent
                            text: "close"
                            iconSize: 14
                            color: Appearance.colors.colOnLayer1
                        }
                    }
                }
            }
        }
    }

    RowLayout {
        width: parent.width
        spacing: 6
        Repeater {
            model: [
                { symbol: "screenshot_region", caption: Translation.tr("Capture"), run: () => ScreenTools.screenshot() },
                { symbol: ScreenTools.recording ? "stop_circle" : "videocam", caption: ScreenTools.recording ? Translation.tr("Stop") : Translation.tr("Record"), run: () => ScreenTools.toggleRecording(), alert: ScreenTools.recording },
                { symbol: "colorize", caption: Translation.tr("Colour"), run: () => ScreenTools.pickColour() },
                { symbol: "document_scanner", caption: Translation.tr("Copy text"), run: () => ScreenTools.copyText() },
                { symbol: "content_paste_search", caption: Translation.tr("Clipboard"), run: () => ScreenTools.clipboard() }
            ]
            NotchButton {
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: 36
                symbol: modelData.symbol
                caption: modelData.caption
                contentColor: modelData.alert ? "#FF453A" : Appearance.colors.colOnLayer1
                onClicked: root.leave(modelData.run)
            }
        }
    }
}
