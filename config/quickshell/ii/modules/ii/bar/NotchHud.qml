import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

// Volume, brightness and charging, shown in the notch. Drag the bar to change the value.
ColumnLayout {
    id: root
    required property var screen
    readonly property string kind: GlobalStates.osdIndicator
    readonly property var brightness: Brightness.getMonitorForScreen(screen)
    readonly property bool muted: Audio.sink?.audio.muted ?? false
    readonly property real value: kind === "volume" ? (muted ? 0 : Audio.sink?.audio.volume ?? 0)
        : kind === "brightness" ? brightness?.brightness ?? 0
        : kind === "gamma" ? Hyprsunset.gamma / 100
        : Battery.percentage
    readonly property string label: kind === "volume" ? Translation.tr("Volume")
        : kind === "brightness" ? Translation.tr("Brightness")
        : kind === "gamma" ? Translation.tr("Gamma")
        : Battery.isPluggedIn ? Translation.tr("Charging") : Translation.tr("On battery")
    spacing: 4

    function setValue(v) {
        const clamped = Math.max(0, Math.min(1, v));
        if (kind === "volume" && Audio.sink) Audio.sink.audio.volume = clamped;
        else if (kind === "brightness") brightness?.setBrightness(Math.max(0.01, clamped));
        else if (kind === "gamma") Hyprsunset.setGamma(clamped * 100);
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 10
        Layout.rightMargin: 10
        spacing: 10

        MaterialSymbol {
            Layout.preferredWidth: 24
            fill: 1
            iconSize: 22
            color: root.kind === "battery" && Battery.isPluggedIn ? "#34C759" : Appearance.colors.colOnLayer1
            text: root.kind === "volume" ? (root.value === 0 ? "volume_off" : root.value < 0.3 ? "volume_mute" : root.value < 0.8 ? "volume_down" : "volume_up")
                : root.kind === "brightness" ? (root.value < 0.6 ? "brightness_5" : "light_mode")
                : root.kind === "gamma" ? "wb_twilight"
                : Battery.isPluggedIn ? "bolt" : "battery_android_full"
        }
        StyledText {
            Layout.preferredWidth: 90
            color: Appearance.colors.colOnLayer1
            font.weight: Font.Medium
            text: root.label
        }
        Item {
            Layout.fillWidth: true
            implicitHeight: 26
            Rectangle {
                id: track
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: drag.pressed || drag.containsMouse ? 9 : 6
                radius: height / 2
                color: ColorUtils.transparentize(Appearance.colors.colOnLayer1, 0.8)
                Behavior on height {
                    NumberAnimation { duration: 150 }
                }
                Rectangle {
                    width: Math.max(parent.height, parent.width * Math.min(1, root.value))
                    height: parent.height
                    radius: parent.radius
                    color: root.kind === "battery" ? (Battery.isPluggedIn ? "#34C759" : Appearance.colors.colOnLayer1) : Appearance.colors.colOnLayer1
                    Behavior on width {
                        enabled: !drag.pressed
                        NumberAnimation {
                            duration: 180
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            }
            MouseArea {
                id: drag
                anchors.fill: parent
                hoverEnabled: true
                enabled: root.kind !== "battery"
                cursorShape: Qt.PointingHandCursor
                onPressed: event => root.setValue(event.x / width)
                onPositionChanged: event => { if (pressed) root.setValue(event.x / width); }
            }
        }
        StyledText {
            Layout.preferredWidth: 44
            horizontalAlignment: Text.AlignRight
            color: Appearance.colors.colSubtext
            text: root.kind === "volume" && root.muted ? Translation.tr("muted") : `${Math.round(root.value * 100)}%`
        }
    }
    StyledText {
        visible: GlobalStates.osdMessage !== ""
        Layout.fillWidth: true
        Layout.leftMargin: 10
        wrapMode: Text.Wrap
        color: Appearance.m3colors.m3error
        text: GlobalStates.osdMessage
    }
}
