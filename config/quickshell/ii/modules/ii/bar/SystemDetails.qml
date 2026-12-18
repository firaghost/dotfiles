pragma ComponentBehavior: Bound
import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import Quickshell
import Quickshell.Services.UPower

// Battery, memory, processor and the batteries of connected devices
Row {
    id: root
    readonly property bool full: Battery.chargeState == UPowerDeviceState.FullyCharged
    readonly property color accent: Battery.isPluggedIn || full ? "#34C759" : Battery.isLow ? Appearance.m3colors.m3error : Appearance.colors.colPrimary
    readonly property real seconds: Battery.isCharging ? Battery.timeToFull : Battery.timeToEmpty

    function formatTime(s) {
        const h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60);
        return h > 0 ? `${h} h ${m} min` : `${m} min`;
    }

    spacing: 20
    UsageRing {
        id: ring
        size: 96
        icon: Battery.isPluggedIn ? "bolt" : "battery_android_full"
        value: Battery.percentage
        color: root.accent
    }
    Column {
        anchors.verticalCenter: ring.verticalCenter
        spacing: 2
        StyledText {
            text: root.full ? Translation.tr("Fully charged") : Battery.isCharging ? Translation.tr("Charging") : Battery.isPluggedIn ? Translation.tr("Plugged in") : Translation.tr("On battery")
            font.pixelSize: Appearance.font.pixelSize.larger
            font.weight: Font.DemiBold
            color: Appearance.colors.colOnLayer1
        }
        StyledText {
            visible: !root.full && root.seconds > 0
            text: (Battery.isCharging ? Translation.tr("%1 until full") : Translation.tr("%1 left")).arg(root.formatTime(root.seconds))
            color: Appearance.colors.colOnLayer1
        }
        StyledText {
            topPadding: 6
            text: [Battery.energyRate > 0.01 ? `${Battery.energyRate.toFixed(1)} W` : "", Translation.tr("Health %1%").arg(Math.round(Battery.health))].filter(Boolean).join("  •  ")
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.colors.colSubtext
        }
    }
    UsageRing {
        size: 72
        icon: "memory"
        label: Translation.tr("Memory")
        value: ResourceUsage.memoryUsedPercentage
    }
    UsageRing {
        size: 72
        icon: "developer_board"
        label: Translation.tr("Processor")
        value: ResourceUsage.cpuUsage
    }
    Repeater { // Headphones, mouse…
        model: ScriptModel {
            values: BluetoothStatus.connectedDevices.filter(d => d.batteryAvailable)
        }
        UsageRing {
            required property var modelData
            size: 72
            icon: /audio|head/.test(modelData.icon) ? "headphones" : /mouse/.test(modelData.icon) ? "mouse" : /keyboard/.test(modelData.icon) ? "keyboard" : "bluetooth"
            value: modelData.battery
            color: value <= 0.2 ? Appearance.m3colors.m3error : "#34C759"
            label: modelData.name
        }
    }
}
