import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Qt5Compat.GraphicalEffects as GE
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.modules.common.panels.lock
import qs.modules.ii.bar as Bar
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray

// Lock screen, after the iPhone's: the wallpaper softened, a big clock, the notch carrying on
// with what it was doing, and only what is useful while locked. Message text never shows here.
MouseArea {
    id: root
    required property LockContext context
    property bool active: false
    readonly property bool requirePasswordToPower: Config.options.lock.security.requirePasswordToPower
    readonly property var player: MprisController.activePlayer
    readonly property bool playing: (player?.trackTitle ?? "") !== ""
    readonly property bool typing: context.currentText.length > 0
    readonly property color glass: "#59000000"
    readonly property color line: "#1FFFFFFF"

    function forceFieldFocus() {
        passwordBox.forceActiveFocus();
    }
    Connections {
        target: context
        function onShouldReFocus() {
            forceFieldFocus();
        }
    }
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton
    onPressed: mouse => forceFieldFocus()
    onPositionChanged: mouse => forceFieldFocus()

    property real shown: 0 // Everything eases in on lock
    Behavior on shown {
        NumberAnimation {
            duration: 600
            easing.type: Easing.OutCubic
        }
    }
    Component.onCompleted: {
        forceFieldFocus();
        shown = 1;
    }

    property bool ctrlHeld: false
    Keys.onPressed: event => {
        root.context.resetClearTimer();
        if (event.key === Qt.Key_Control) root.ctrlHeld = true;
        if (event.key === Qt.Key_Escape) root.context.currentText = "";
        forceFieldFocus();
    }
    Keys.onReleased: event => {
        if (event.key === Qt.Key_Control) root.ctrlHeld = false;
        forceFieldFocus();
    }

    // The wallpaper, blurred and dimmed, so the lock never shows what was open
    Image {
        id: wallpaper
        anchors.fill: parent
        readonly property string path: Config.options.background.wallpaperPath
        source: /\.(mp4|webm|mkv|avi|mov)$/i.test(path) ? Config.options.background.thumbnailPath : path
        sourceSize.width: root.width / 2
        sourceSize.height: root.height / 2
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
    }
    MultiEffect {
        anchors.fill: parent
        source: wallpaper
        blurEnabled: true
        blur: 1
        blurMax: 64
        saturation: 0.1
        scale: 1.06 - 0.06 * root.shown // Settles in as it locks
    }
    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: 0.38
    }

    Item {
        anchors.fill: parent
        opacity: root.shown

        // The notch, carrying on: the song while one plays, otherwise the buddy, who shuts its eyes while you type
        Rectangle {
            id: notch
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.playing ? 420 : 185
            height: 34
            color: "black"
            bottomLeftRadius: 16
            bottomRightRadius: 16
            Behavior on width {
                SpringAnimation { spring: 5; damping: 0.42; mass: 1.1; epsilon: 0.2 }
            }
            RowLayout {
                visible: root.playing
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 14
                spacing: 8
                ClippingRectangle {
                    implicitWidth: 22
                    implicitHeight: 22
                    radius: 5
                    color: Appearance.colors.colSecondaryContainer
                    StyledImage {
                        anchors.fill: parent
                        source: root.player?.trackArtUrl ?? ""
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.height: 44
                    }
                }
                StyledText {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: Lyrics.available && Lyrics.line !== "" ? Lyrics.line : [StringUtils.cleanMusicTitle(root.player?.trackTitle), root.player?.trackArtist].filter(Boolean).join(" – ")
                    font.pixelSize: Appearance.font.pixelSize.small
                    font.weight: Font.Medium
                    color: "white"
                    opacity: MprisController.isPlaying ? 1 : 0.55
                }
                Bar.MusicBars {
                    Layout.preferredHeight: 14
                    visible: MprisController.isPlaying
                    color: AlbumColor.accent
                    playing: MprisController.isPlaying && GlobalStates.screenLocked
                }
            }
            Bar.NotchIdle {
                visible: !root.playing
                anchors.fill: parent
                showText: false
                awake: visible && GlobalStates.screenLocked
                mood: GlobalStates.screenUnlockFailed ? "error" : root.context.unlockInProgress ? "think" : root.typing ? "shy" : "idle"
                accent: GlobalStates.screenUnlockFailed ? "#FF9A8D" : "#7DEFE6"
                backdrop: "black"
            }
        }
        RoundCorner {
            anchors.right: notch.left
            implicitSize: 10
            color: "black"
            corner: RoundCorner.CornerEnum.TopRight
        }
        RoundCorner {
            anchors.left: notch.right
            implicitSize: 10
            color: "black"
            corner: RoundCorner.CornerEnum.TopLeft
        }

        // Date and a big clock
        Column {
            id: clock
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.12
            spacing: -6
            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.locale().toString(DateTime.clock.date, "dddd, d MMMM")
                font.pixelSize: 24
                font.weight: Font.DemiBold
                color: "#E6FFFFFF"
            }
            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                // The clock's own format, without AM/PM: the size says it all
                text: /ap/i.test(Config.options?.time.format ?? "") ? Qt.locale().toString(DateTime.clock.date, "h:mm AP").replace(/\s*\S*$/, "") : Qt.locale().toString(DateTime.clock.date, "hh:mm")
                font.pixelSize: 132
                font.weight: Font.DemiBold
                font.letterSpacing: -4
                font.features: ({ "tnum": 1 })
                color: "white"
            }
        }

        // What came in, as counts only
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: clock.bottom
            anchors.topMargin: 18
            spacing: 8
            Repeater {
                model: ScriptModel {
                    values: {
                        const counts = {};
                        Notifications.list.forEach(n => counts[n.appName] = { name: n.appName, icon: n.appIcon || n.desktopEntry, count: (counts[n.appName]?.count ?? 0) + 1 });
                        return Object.values(counts).sort((a, b) => b.count - a.count).slice(0, 4);
                    }
                }
                Rectangle {
                    id: appChip
                    required property var modelData
                    width: chip.implicitWidth + 24
                    height: 36
                    radius: 18
                    color: root.glass
                    border.color: root.line
                    Row {
                        id: chip
                        anchors.centerIn: parent
                        spacing: 8
                        IconImage {
                            anchors.verticalCenter: parent.verticalCenter
                            implicitSize: 18
                            source: `${appChip.modelData.icon}`.startsWith("/") ? appChip.modelData.icon : Quickshell.iconPath(appChip.modelData.icon, "mail-message-new")
                        }
                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Translation.tr("%1 · %2").arg(appChip.modelData.name).arg(appChip.modelData.count)
                            font.weight: Font.Medium
                            color: "white"
                        }
                    }
                }
            }
        }

        // Now playing
        Rectangle {
            visible: root.playing
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: login.top
            anchors.bottomMargin: 40
            width: 440
            height: 104
            radius: 26
            color: root.glass
            border.color: root.line
            RowLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 14
                ClippingRectangle {
                    implicitWidth: 76
                    implicitHeight: 76
                    radius: 14
                    color: Appearance.colors.colSecondaryContainer
                    StyledImage {
                        anchors.fill: parent
                        source: root.player?.trackArtUrl ?? ""
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.height: 152
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    StyledText {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: StringUtils.cleanMusicTitle(root.player?.trackTitle) || ""
                        font.pixelSize: Appearance.font.pixelSize.large
                        font.weight: Font.DemiBold
                        color: "white"
                    }
                    StyledText {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: root.player?.trackArtist ?? ""
                        color: Qt.lighter(AlbumColor.accent, 1.2)
                    }
                    Rectangle { // How far the song is
                        Layout.fillWidth: true
                        Layout.topMargin: 8
                        implicitHeight: 4
                        radius: 2
                        color: "#33FFFFFF"
                        Rectangle {
                            width: parent.width * Math.min(1, (root.player?.position ?? 0) / (root.player?.length || 1))
                            height: parent.height
                            radius: 2
                            color: "white"
                        }
                    }
                }
                Row {
                    spacing: 2
                    Repeater {
                        model: [
                            { symbol: "skip_previous", act: () => root.player.previous() },
                            { symbol: MprisController.isPlaying ? "pause" : "play_arrow", act: () => MprisController.togglePlaying() },
                            { symbol: "skip_next", act: () => root.player.next() }
                        ]
                        RippleButton {
                            required property var modelData
                            implicitWidth: 40
                            implicitHeight: 40
                            buttonRadius: 20
                            colBackground: "transparent"
                            onClicked: {
                                modelData.act();
                                root.forceFieldFocus();
                            }
                            contentItem: MaterialSymbol {
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: parent.modelData.symbol
                                fill: 1
                                iconSize: 28
                                color: "white"
                            }
                        }
                    }
                }
            }
            Timer { // Players do not announce their position
                interval: 1000
                repeat: true
                running: MprisController.isPlaying && GlobalStates.screenLocked
                onTriggered: root.player?.positionChanged()
            }
        }

        // You and the password
        Column {
            id: login
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 56
            spacing: 14
            ClippingRectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 64
                height: 64
                radius: 32
                color: root.glass
                border.color: root.line
                MaterialSymbol {
                    anchors.centerIn: parent
                    text: "person"
                    fill: 1
                    iconSize: 36
                    color: "white"
                }
                Image {
                    anchors.fill: parent
                    source: `file://${Quickshell.env("HOME")}/.face`
                    sourceSize.width: 128
                    fillMode: Image.PreserveAspectCrop
                    visible: status === Image.Ready
                }
            }
            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: SystemInfo.username
                font.pixelSize: Appearance.font.pixelSize.large
                font.weight: Font.DemiBold
                color: "white"
            }
            Toolbar {
                id: mainIsland
                anchors.horizontalCenter: parent.horizontalCenter
                enableShadow: false
                colBackground: root.glass

                Loader { // Fingerprint
                    Layout.leftMargin: 10
                    Layout.rightMargin: 6
                    Layout.alignment: Qt.AlignVCenter
                    active: root.context.fingerprintsConfigured
                    visible: active
                    sourceComponent: MaterialSymbol {
                        fill: 1
                        text: "fingerprint"
                        iconSize: Appearance.font.pixelSize.hugeass
                        color: "white"
                    }
                }

                ToolbarTextField {
                    id: passwordBox
                    implicitWidth: 260
                    Layout.rightMargin: -Layout.leftMargin
                    placeholderText: GlobalStates.screenUnlockFailed ? Translation.tr("Incorrect password") : root.context.targetAction === LockContext.ActionEnum.Poweroff ? Translation.tr("Password to shut down") : root.context.targetAction === LockContext.ActionEnum.Reboot ? Translation.tr("Password to restart") : Translation.tr("Enter password")
                    placeholderTextColor: GlobalStates.screenUnlockFailed ? "#FF9A8D" : "#B3FFFFFF"
                    clip: true
                    font.pixelSize: Appearance.font.pixelSize.small
                    selectedTextColor: materialShapeChars ? "transparent" : Appearance.colors.colOnSecondaryContainer
                    selectionColor: materialShapeChars ? "transparent" : Appearance.colors.colSecondaryContainer
                    enabled: !root.context.unlockInProgress
                    echoMode: TextInput.Password
                    inputMethodHints: Qt.ImhSensitiveData
                    onTextChanged: root.context.currentText = this.text
                    onAccepted: root.context.tryUnlock(root.ctrlHeld)
                    Connections {
                        target: root.context
                        function onCurrentTextChanged() {
                            passwordBox.text = root.context.currentText;
                        }
                    }
                    Keys.onPressed: event => root.context.resetClearTimer()
                    layer.enabled: true
                    layer.effect: GE.OpacityMask {
                        maskSource: Rectangle {
                            width: passwordBox.width - 8
                            height: passwordBox.height
                            radius: height / 2
                        }
                    }
                    ErrorShakeAnimation {
                        id: wrongPasswordShakeAnim
                        target: mainIsland
                    }
                    Connections {
                        target: GlobalStates
                        function onScreenUnlockFailedChanged() {
                            if (GlobalStates.screenUnlockFailed) wrongPasswordShakeAnim.restart();
                        }
                    }
                    property bool materialShapeChars: Config.options.lock.materialShapeChars
                    color: ColorUtils.transparentize("white", materialShapeChars ? 1 : 0)
                    Loader {
                        active: passwordBox.materialShapeChars
                        anchors {
                            fill: parent
                            leftMargin: passwordBox.padding
                            rightMargin: passwordBox.padding
                        }
                        sourceComponent: PasswordChars {
                            length: root.context.currentText.length
                            selectionStart: passwordBox.selectionStart
                            selectionEnd: passwordBox.selectionEnd
                            cursorPosition: passwordBox.cursorPosition
                        }
                    }
                }

                ToolbarButton {
                    id: confirmButton
                    implicitWidth: height
                    toggled: true
                    enabled: !root.context.unlockInProgress
                    colBackgroundToggled: "white"
                    onClicked: root.context.tryUnlock()
                    contentItem: MaterialSymbol {
                        anchors.centerIn: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        iconSize: 24
                        text: root.context.targetAction === LockContext.ActionEnum.Poweroff ? "power_settings_new" : root.context.targetAction === LockContext.ActionEnum.Reboot ? "restart_alt" : root.ctrlHeld ? "coffee" : "arrow_forward"
                        color: confirmButton.enabled ? "black" : Appearance.colors.colSubtext
                    }
                }
            }
        }

        // Keyboard layout, only when there is more than one to be on
        Row {
            visible: HyprlandXkb.layoutCodes.length > 1 || fcitx.visible
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.margins: 28
            spacing: 8
            MaterialSymbol {
                anchors.verticalCenter: parent.verticalCenter
                fill: 1
                text: "keyboard_alt"
                iconSize: Appearance.font.pixelSize.huge
                color: "white"
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: HyprlandXkb.currentLayoutCode
                color: "white"
                animateChange: true
            }
            Bar.SysTray {
                id: fcitx
                anchors.verticalCenter: parent.verticalCenter
                showSeparator: false
                showOverflowMenu: false
                pinnedItems: SystemTray.items.values.filter(i => i.id == "Fcitx")
                visible: pinnedItems.length > 0
            }
        }

        // Battery and power, out of the way
        Row {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 24
            spacing: 4
            Row {
                visible: Battery.available
                anchors.verticalCenter: parent.verticalCenter
                rightPadding: 8
                spacing: 4
                MaterialSymbol {
                    anchors.verticalCenter: parent.verticalCenter
                    fill: 1
                    text: Battery.isCharging ? "bolt" : "battery_android_full"
                    iconSize: Appearance.font.pixelSize.huge
                    color: Battery.isLow && !Battery.isCharging ? "#FF9A8D" : "white"
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: `${Math.round(Battery.percentage * 100)}%`
                    color: Battery.isLow && !Battery.isCharging ? "#FF9A8D" : "white"
                }
            }
            CornerButton {
                symbol: "dark_mode"
                caption: Translation.tr("Sleep")
                onClicked: Session.suspend()
            }
            GuardedButton {
                symbol: "power_settings_new"
                caption: Translation.tr("Shut down")
                targetAction: LockContext.ActionEnum.Poweroff
            }
            GuardedButton {
                symbol: "restart_alt"
                caption: Translation.tr("Restart")
                targetAction: LockContext.ActionEnum.Reboot
            }
        }
    }

    component CornerButton: RippleButton {
        id: cornerButton
        property string symbol
        property string caption
        implicitWidth: 40
        implicitHeight: 40
        buttonRadius: 20
        colBackground: "transparent"
        colBackgroundToggled: "white"
        Accessible.name: caption
        contentItem: MaterialSymbol {
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: cornerButton.symbol
            fill: 1
            iconSize: 22
            color: cornerButton.toggled ? "black" : "white"
        }
    }
    component GuardedButton: CornerButton { // Shutting down or restarting asks for the password first
        id: guarded
        required property var targetAction
        toggled: root.context.targetAction === guarded.targetAction
        onClicked: {
            if (!root.requirePasswordToPower) {
                root.context.unlocked(guarded.targetAction);
                return;
            }
            if (root.context.targetAction === guarded.targetAction) root.context.resetTargetAction();
            else {
                root.context.targetAction = guarded.targetAction;
                root.context.shouldReFocus();
            }
        }
    }
}
