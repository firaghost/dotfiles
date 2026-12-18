import QtQuick
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

QuickToggleModel {
    name: Translation.tr("Hotspot")
    available: Network.hotspotAvailable
    toggled: Network.hotspotActive
    icon: toggled ? "wifi_tethering" : "wifi_tethering_off"
    statusText: Network.hotspotBusy ? Translation.tr("Please wait…")
        : !toggled ? Translation.tr("Off")
        : Network.hotspotClients === 0 ? Translation.tr("On")
        : Network.hotspotClients === 1 ? Translation.tr("1 device")
        : Translation.tr("%1 devices").arg(Network.hotspotClients)
    tooltipText: Translation.tr("Share this laptop's internet over Wi-Fi")
    mainAction: () => Network.toggleHotspot()

    // NetworkManager does not announce devices joining or leaving
    property Timer clientsTimer: Timer {
        interval: 4000
        repeat: true
        triggeredOnStart: true
        running: GlobalStates.sidebarRightOpen
        onTriggered: Network.updateHotspot()
    }
}
