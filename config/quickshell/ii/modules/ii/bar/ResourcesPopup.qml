import qs.services
import QtQuick

StyledPopup {
    id: root

    function usage(used, total) {
        return `${(used / 1048576).toFixed(1)} / ${(total / 1048576).toFixed(1)} GB`;
    }

    Row {
        spacing: 28
        UsageRing {
            icon: "memory"
            label: Translation.tr("Memory")
            value: ResourceUsage.memoryUsedPercentage
            detail: root.usage(ResourceUsage.memoryUsed, ResourceUsage.memoryTotal)
        }
        UsageRing {
            icon: "planner_review"
            label: Translation.tr("Processor")
            value: ResourceUsage.cpuUsage
            detail: value > 0.8 ? Translation.tr("Busy") : value > 0.3 ? Translation.tr("Working") : Translation.tr("Calm")
        }
        UsageRing {
            visible: ResourceUsage.swapTotal > 0
            icon: "swap_horiz"
            label: Translation.tr("Swap")
            value: ResourceUsage.swapUsedPercentage
            detail: root.usage(ResourceUsage.swapUsed, ResourceUsage.swapTotal)
        }
    }
}
