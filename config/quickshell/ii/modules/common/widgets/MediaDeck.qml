pragma ComponentBehavior: Bound
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Widgets

// Turntable: a spinning record inside a seekable progress ring and a live spectrum, with a volume knob
Item {
    id: root
    required property MprisPlayer player
    property list<real> spectrum: [] // 0-1000 per bar
    readonly property color faint: ColorUtils.transparentize(Appearance.colors.colOnLayer1, 0.84)
    readonly property bool playing: player?.isPlaying ?? false
    readonly property bool hasLength: (player?.lengthSupported ?? false) && player.length > 0
    readonly property real progress: !hasLength ? 0 : platter.seeking ? platter.seekTo : Math.max(0, Math.min(1, player.position / player.length))
    readonly property bool ownVolume: MprisController.hasOwnVolume(player)
    implicitHeight: 168

    Process { // Live levels for the spectrum around the record
        running: root.visible && root.playing
        onRunningChanged: if (!running) root.spectrum = []
        command: ["cava", "-p", `${FileUtils.trimFileProtocol(Directories.scriptPath)}/cava/raw_output_config.txt`]
        stdout: SplitParser {
            onRead: data => root.spectrum = data.split(";").map(p => parseFloat(p)).filter(p => !isNaN(p))
        }
    }

    Timer { // Players do not announce their position
        running: root.playing
        interval: 500
        repeat: true
        onTriggered: root.player.positionChanged()
    }

    ClippingRectangle { // Cover, blurred into a soft glow
        anchors.fill: parent
        radius: 28
        color: Appearance.colors.colLayer1
        StyledImage {
            id: glow
            anchors.fill: parent
            visible: false
            source: root.player?.trackArtUrl ?? ""
            fillMode: Image.PreserveAspectCrop
            sourceSize.height: 64
            asynchronous: true
        }
        MultiEffect {
            anchors.fill: parent
            anchors.margins: -30
            source: glow
            visible: glow.status === Image.Ready
            blurEnabled: true
            blur: 1
            blurMax: 64
            saturation: 0.2
            opacity: 0.2
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 16
        spacing: 12

        Item {
            id: platter
            readonly property real disc: 96
            readonly property real ring: 55 // Radius
            property bool seeking: false
            property real seekTo: 0
            implicitWidth: 152
            implicitHeight: 152

            Repeater { // Spectrum, mirrored left and right
                model: 60
                Item {
                    id: ray
                    required property int index
                    readonly property int band: Math.floor((index < 30 ? index : 59 - index) / 30 * root.spectrum.length)
                    readonly property real level: Math.max(0, Math.min(1, (root.spectrum[band] ?? 0) / 1000))
                    anchors.fill: parent
                    rotation: (index + 0.5) * 6
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.verticalCenter
                        anchors.bottomMargin: platter.ring + 6
                        width: 2
                        height: 2 + ray.level * 12
                        radius: 1
                        color: Appearance.colors.colPrimary
                        opacity: 0.3 + ray.level * 0.7
                    }
                }
            }

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: 4
                    strokeColor: root.faint
                    fillColor: "transparent"
                    PathAngleArc {
                        centerX: platter.width / 2
                        centerY: platter.height / 2
                        radiusX: platter.ring
                        radiusY: platter.ring
                        startAngle: 0
                        sweepAngle: 360
                    }
                }
                ShapePath {
                    strokeWidth: root.hasLength ? 4 : -1
                    strokeColor: Appearance.colors.colPrimary
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        centerX: platter.width / 2
                        centerY: platter.height / 2
                        radiusX: platter.ring
                        radiusY: platter.ring
                        startAngle: -90
                        sweepAngle: Math.max(0.1, root.progress * 360)
                    }
                }
            }
            Item { // Seek handle
                anchors.fill: parent
                visible: root.hasLength && root.player.canSeek
                rotation: root.progress * 360
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height / 2 - platter.ring - height / 2
                    width: platterArea.onRing || platter.seeking ? 14 : 10
                    height: width
                    radius: width / 2
                    color: Appearance.colors.colPrimary
                    Behavior on width {
                        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                    }
                }
            }

            VinylDisc {
                anchors.centerIn: parent
                size: platter.disc
                artUrl: root.player?.trackArtUrl ?? ""
                spinning: root.playing
                scale: platterArea.pressed && !platter.seeking ? 0.96 : 1
                Behavior on scale {
                    animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                }
            }

            MouseArea { // The ring seeks, the record plays and pauses
                id: platterArea
                property bool onRing: false
                anchors.fill: parent
                hoverEnabled: true
                preventStealing: true
                cursorShape: Qt.PointingHandCursor
                function isRing(x, y) {
                    return root.hasLength && root.player.canSeek && Math.hypot(x - width / 2, y - height / 2) > platter.disc / 2;
                }
                function aim(x, y) {
                    platter.seekTo = ((Math.atan2(y - height / 2, x - width / 2) / (2 * Math.PI)) + 1.25) % 1;
                }
                onPressed: mouse => {
                    if (!isRing(mouse.x, mouse.y)) return;
                    aim(mouse.x, mouse.y);
                    platter.seeking = true;
                }
                onPositionChanged: mouse => {
                    onRing = isRing(mouse.x, mouse.y);
                    if (platter.seeking) aim(mouse.x, mouse.y);
                }
                onExited: onRing = false
                onCanceled: platter.seeking = false
                onReleased: mouse => {
                    if (platter.seeking) {
                        root.player.position = platter.seekTo * root.player.length;
                        platter.seeking = false;
                    } else if (containsMouse && !isRing(mouse.x, mouse.y) && root.player?.canTogglePlaying) {
                        MprisController.toggle(root.player);
                    }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            StyledText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                font.pixelSize: Appearance.font.pixelSize.large
                font.weight: Font.DemiBold
                color: Appearance.colors.colOnLayer0
                text: StringUtils.cleanMusicTitle(root.player?.trackTitle) || Translation.tr("Nothing playing")
            }
            StyledText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colSubtext
                text: root.player?.trackArtist || root.player?.identity || ""
            }
            StyledText {
                visible: root.hasLength
                font.pixelSize: Appearance.font.pixelSize.smallest
                color: Appearance.colors.colSubtext
                text: `${StringUtils.friendlyTimeForSeconds(root.progress * (root.player?.length ?? 0))} / ${StringUtils.friendlyTimeForSeconds(root.player?.length ?? 0)}`
            }
            RowLayout {
                Layout.topMargin: 8
                spacing: 6
                DeckButton {
                    symbol: "skip_previous"
                    enabled: root.player?.canGoPrevious ?? false
                    onClicked: root.player.previous()
                }
                DeckButton {
                    size: 42
                    toggled: true
                    symbol: root.playing ? "pause" : "play_arrow"
                    enabled: root.player?.canTogglePlaying ?? false
                    onClicked: MprisController.toggle(root.player)
                }
                DeckButton {
                    symbol: "skip_next"
                    enabled: root.player?.canGoNext ?? false
                    onClicked: root.player.next()
                }
            }
        }

        Knob {
            value: root.ownVolume ? root.player.volume : (Audio.sink?.audio?.volume ?? 0)
            tooltipText: root.ownVolume ? Translation.tr("%1 volume").arg(root.player.identity) : Translation.tr("System volume")
            onMoved: newValue => {
                if (root.ownVolume) root.player.volume = newValue;
                else if (Audio.sink?.audio) Audio.sink.audio.volume = newValue;
            }
        }
    }

    component DeckButton: RippleButton {
        id: deckButton
        required property string symbol
        property real size: 32
        implicitWidth: size
        implicitHeight: size
        buttonRadius: size / 2
        contentItem: Item {
            MaterialSymbol {
                anchors.centerIn: parent
                text: deckButton.symbol
                fill: 1
                iconSize: deckButton.size * 0.62
                color: deckButton.toggled ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer1
            }
        }
    }
}
