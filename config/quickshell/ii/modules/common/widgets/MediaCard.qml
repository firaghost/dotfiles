pragma ComponentBehavior: Bound
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Mpris

// What one player is playing, with its controls. Used by the side panel and the media popup
SmoothCard {
    id: root
    required property MprisPlayer player
    property bool showOutputButton: false
    signal openOutput()
    readonly property color colOff: ColorUtils.transparentize(Appearance.colors.colOnLayer1, 0.86)
    implicitHeight: 150
    radius: 28
    borderColor: ColorUtils.transparentize(Appearance.colors.colOnLayer0, 0.92)

    component MediaButton: RippleButton {
        id: mediaButton
        required property string symbol
        property real iconSize: 24
        implicitWidth: 36
        implicitHeight: 36
        buttonRadius: height / 2
        contentItem: Item {
            MaterialSymbol {
                anchors.centerIn: parent
                text: mediaButton.symbol
                fill: 1
                iconSize: mediaButton.iconSize
                color: Appearance.colors.colOnLayer1
            }
        }
    }

    Timer { // Players do not announce their position
        running: root.player?.isPlaying ?? false
        interval: 1000
        repeat: true
        onTriggered: root.player.positionChanged()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 6

        RowLayout {
            spacing: 10
            VinylDisc {
                size: 46
                artUrl: root.player?.trackArtUrl ?? ""
                spinning: (root.player?.isPlaying ?? false) && GlobalStates.sidebarRightOpen
            }
            Column {
                Layout.fillWidth: true
                StyledText {
                    width: parent.width
                    elide: Text.ElideRight
                    font.weight: Font.DemiBold
                    font.pixelSize: Appearance.font.pixelSize.small
                    color: root.player ? Appearance.colors.colOnLayer1 : Appearance.colors.colSubtext
                    text: StringUtils.cleanMusicTitle(root.player?.trackTitle) || Translation.tr("Nothing playing")
                }
                StyledText {
                    width: parent.width
                    visible: text !== ""
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: Appearance.colors.colSubtext
                    text: root.player?.trackArtist ?? ""
                }
            }
            MediaButton {
                implicitWidth: 28
                implicitHeight: 28
                symbol: "media_output"
                iconSize: 18
                visible: root.showOutputButton
                onClicked: root.openOutput()
                StyledToolTip {
                    text: Translation.tr("Choose where sound plays")
                }
            }
        }

        Item { Layout.fillHeight: true }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 8
            enabled: root.player !== null
            MediaButton {
                symbol: "skip_previous"
                enabled: root.player?.canGoPrevious ?? false
                onClicked: root.player.previous()
            }
            MediaButton {
                symbol: root.player?.isPlaying ? "pause" : "play_arrow"
                iconSize: 30
                enabled: root.player?.canTogglePlaying ?? false
                onClicked: MprisController.toggle(root.player)
            }
            MediaButton {
                symbol: "skip_next"
                enabled: root.player?.canGoNext ?? false
                onClicked: root.player.next()
            }
        }

        Item { Layout.fillHeight: true }

        Loader {
            Layout.fillWidth: true
            active: (root.player?.lengthSupported ?? false) && root.player.length > 0
            sourceComponent: MouseArea {
                id: seekArea
                readonly property real length: Math.max(root.player?.length ?? 1, 1)
                readonly property real progress: Math.max(0, Math.min(1, (pressed ? mouseX / width : (root.player?.position ?? 0) / length)))
                implicitHeight: 26
                enabled: root.player?.canSeek ?? false
                hoverEnabled: true
                preventStealing: true
                cursorShape: Qt.PointingHandCursor
                onReleased: root.player.position = progress * length

                ClippingRectangle {
                    y: 4
                    width: parent.width
                    height: seekArea.containsMouse ? 7 : 4
                    radius: height / 2
                    color: root.colOff
                    Behavior on height {
                        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                    }
                    Rectangle {
                        width: parent.width * seekArea.progress
                        height: parent.height
                        radius: height / 2
                        color: Appearance.colors.colPrimary
                    }
                }
                StyledText {
                    anchors.bottom: parent.bottom
                    font.pixelSize: Appearance.font.pixelSize.smallest
                    color: Appearance.colors.colSubtext
                    text: StringUtils.friendlyTimeForSeconds(seekArea.progress * seekArea.length)
                }
                StyledText {
                    anchors.bottom: parent.bottom
                    anchors.right: parent.right
                    font.pixelSize: Appearance.font.pixelSize.smallest
                    color: Appearance.colors.colSubtext
                    text: StringUtils.friendlyTimeForSeconds(seekArea.length)
                }
            }
        }
    }
}
