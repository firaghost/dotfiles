import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

// Minimize button on the window in use. Hyprland tells apps it cannot minimize, so the button they
// draw themselves does nothing: this one lies over it.
Scope {
    id: root
    // Their own button is drawn at a known spot: only take the click there
    readonly property bool over: /^(org\.telegram|com\.ayugram|google-chrome|chromium|chrome-|code|com\.microsoft\.vscode|antigravity|com\.stremio|org\.gnome\.|com\.saivert|com\.github\.johnfactotum|re\.fossplant|org\.freedesktop\.piper)/i.test(win?.class ?? "")
    // Have a close button in the corner: stay left of it
    readonly property bool beside: over || /^(firefox|tor browser|spotify|slack|discord|equibop|postman|todoist|steam|jetbrains)/i.test(win?.class ?? "")
    readonly property bool slim: /^org\.kde\./.test(win?.class ?? "") // Their menu button is in that corner
    readonly property Toplevel toplevel: ToplevelManager.activeToplevel
    readonly property var win: HyprlandData.clientForToplevel(toplevel) ?? null
    readonly property var monitor: HyprlandData.monitors.find(m => m.id === win?.monitor) ?? null
    readonly property bool wanted: (toplevel?.activated ?? false) && win !== null && monitor !== null
        && win.fullscreen !== 2 && win.workspace.name !== "special:minimized"
        && !GlobalStates.sidebarRightOpen && !GlobalStates.overviewOpen && !GlobalStates.screenLocked

    Timer { // Events come before the window reaches its place, so look again once it has settled
        id: settle
        interval: 500
        onTriggered: HyprlandData.updateWindowList()
    }
    Connections {
        target: Hyprland
        function onRawEvent() { settle.restart(); }
    }

    Timer { // Hyprland sends no event while a window is dragged
        running: root.wanted && root.win.floating
        interval: 500
        repeat: true
        onTriggered: HyprlandData.updateWindowList()
    }

    LazyLoader {
        active: root.wanted
        component: PanelWindow {
            screen: Quickshell.screens.find(s => s.name === root.monitor?.name) ?? null
            WlrLayershell.namespace: "quickshell:windowButton"
            WlrLayershell.layer: WlrLayer.Top
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            anchors {
                top: true
                left: true
            }
            margins {
                top: (root.win?.at[1] ?? 0) - (root.monitor?.y ?? 0) + (root.slim ? 0 : 6)
                left: (root.win?.at[0] ?? 0) - (root.monitor?.x ?? 0) + (root.win?.size[0] ?? 0) - implicitWidth - (root.slim ? 24 : root.beside ? 38 : 8)
            }
            implicitWidth: root.slim ? 44 : root.beside ? 32 : 28
            implicitHeight: root.slim ? 14 : 28

            RippleButton {
                anchors.fill: parent
                buttonRadius: height / 2
                opacity: hovered || root.over ? 1 : 0.6
                colBackground: ColorUtils.transparentize(Appearance.colors.colLayer2, root.over ? 1 : 0.2)
                colBackgroundHover: ColorUtils.transparentize(Appearance.colors.colOnLayer1, root.over ? 0.85 : 0.75)
                onClicked: HyprlandData.minimize(root.toplevel)
                Accessible.name: Translation.tr("Minimize")
                contentItem: Item {
                    MaterialSymbol {
                        visible: !root.over
                        anchors.centerIn: parent
                        text: "minimize"
                        iconSize: root.slim ? 14 : 18
                        color: Appearance.colors.colOnLayer1
                    }
                }
            }
        }
    }
}
