pragma ComponentBehavior: Bound
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Widgets

// What is playing on the turntable, and the other open players below it
ColumnLayout {
    id: root
    readonly property MprisPlayer activePlayer: MprisController.activePlayer
    readonly property var meaningfulPlayers: MprisController.distinct(MprisController.players)
    readonly property MprisPlayer deckPlayer: meaningfulPlayers.includes(activePlayer) ? activePlayer : (meaningfulPlayers[0] ?? null)
    spacing: 8

    MediaDeck {
        visible: root.deckPlayer !== null
        Layout.fillWidth: true
        player: root.deckPlayer
    }

    Flow {
        id: others
        visible: root.meaningfulPlayers.length > 1
        Layout.fillWidth: true
        spacing: 6
        Repeater { // Everything else that is open: click one to put it on the deck
            model: ScriptModel {
                values: root.meaningfulPlayers.filter(p => p !== root.deckPlayer)
            }
            delegate: RippleButton {
                id: otherPlayer
                required property MprisPlayer modelData
                readonly property string name: [...new Set([StringUtils.cleanMusicTitle(modelData.trackTitle), modelData.trackArtist || MprisController.sourceName(modelData)])].filter(Boolean).join(" • ")
                implicitWidth: Math.min(others.width, label.implicitWidth + 88)
                implicitHeight: 40
                buttonRadius: 20
                colBackground: Appearance.colors.colLayer1
                onClicked: MprisController.trackedPlayer = modelData
                contentItem: RowLayout {
                    spacing: 8
                    IconImage {
                        Layout.leftMargin: 6
                        implicitSize: 22
                        source: MprisController.sourceIcon(otherPlayer.modelData)
                    }
                    StyledText {
                        id: label
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        color: Appearance.colors.colOnLayer1
                        text: otherPlayer.name
                    }
                    RippleButton {
                        Layout.rightMargin: 4
                        implicitWidth: 30
                        implicitHeight: 30
                        buttonRadius: 15
                        enabled: otherPlayer.modelData.canTogglePlaying
                        onClicked: MprisController.toggle(otherPlayer.modelData)
                        contentItem: Item {
                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: otherPlayer.modelData.isPlaying ? "pause" : "play_arrow"
                                fill: 1
                                iconSize: 22
                                color: Appearance.colors.colOnLayer1
                            }
                        }
                    }
                }
            }
        }
    }
}
