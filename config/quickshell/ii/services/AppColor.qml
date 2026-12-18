pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

/**
 * The colour of whatever is in front of you, for the eyes: a website's own colour in a browser
 * (its icon says nothing about the page), else the liveliest colour of the app's icon.
 */
Singleton {
    id: root
    readonly property string appId: ToplevelManager.activeToplevel?.appId ?? ""
    readonly property string title: (ToplevelManager.activeToplevel?.title ?? "").toLowerCase()
    readonly property bool browser: /chrom|firefox|brave|zen|vivaldi|edge|librewolf|opera|floorp|epiphany|qutebrowser/i.test(appId)
    // Sites known by their colour, matched on the tab's title
    readonly property var sites: [
        [/youtube/, "#FF5A52"], [/netflix/, "#E8343C"], [/twitch/, "#A970FF"], [/crunchyroll/, "#FF8A3D"],
        [/github/, "#B392F0"], [/gitlab/, "#FC8A4B"], [/stack overflow/, "#F7943E"],
        [/claude/, "#E8946A"], [/chatgpt|openai/, "#5ED6B4"], [/gemini/, "#7FA8FF"], [/perplexity/, "#4FD1C5"],
        [/gmail|inbox/, "#F06A5F"], [/outlook/, "#4AA3F0"], [/telegram/, "#4DB3F0"], [/whatsapp/, "#4FD27A"], [/discord/, "#8C9BFF"],
        [/instagram/, "#F2649B"], [/\/ x\b|twitter/, "#7CC4FF"], [/reddit/, "#FF7043"], [/tiktok/, "#5EF0E8"], [/facebook|messenger/, "#5C9DFF"],
        [/linkedin/, "#5AA6E8"], [/pinterest/, "#F0505E"], [/amazon/, "#FFAE42"], [/spotify/, "#4FDB7F"], [/soundcloud/, "#FF8C3A"],
        [/wikipedia/, "#D8D8D8"], [/google docs|docs\.google/, "#6FA8FF"], [/google sheets|sheets/, "#4FC97E"], [/notion/, "#E8E8E8"],
        [/figma/, "#B78CFF"], [/canva/, "#5FD4E8"], [/maps/, "#5FC982"], [/calendar/, "#6FA8FF"], [/duolingo/, "#7AD64F"]
    ]
    readonly property string site: {
        if (!browser) return "";
        for (const [test, colour] of sites) if (test.test(title)) return colour;
        return "";
    }
    readonly property color accent: {
        if (site !== "") return site;
        let best = null;
        for (const c of quantizer.colors) {
            if (!best || c.hsvSaturation * c.hsvValue > best.hsvSaturation * best.hsvValue) best = c;
        }
        if (!best || best.hsvSaturation < 0.15) return "#8FD49A"; // No colour to take: its own green
        return Qt.hsla(best.hslHue, Math.min(0.85, Math.max(0.5, best.hslSaturation)), 0.68, 1);
    }
    // The icon's file: the quantizer cannot read the shell's image://icon addresses. Looked up once per app
    property string iconFile: ""
    onAppIdChanged: {
        finder.running = false;
        if (appId !== "") finder.running = true;
    }
    Process {
        id: finder
        command: ["bash", "-c", 'look() { local n="$1"; [ -f "$n" ] && { echo "$n"; return 0; }; for d in ~/.local/share/icons/hicolor /usr/share/icons/hicolor; do for s in 256x256 128x128 96x96 64x64 48x48; do [ -f "$d/$s/apps/$n.png" ] && { echo "$d/$s/apps/$n.png"; return 0; }; done; done; for f in /usr/share/pixmaps/"$n".png /usr/share/icons/hicolor/scalable/apps/"$n".svg ~/.local/share/icons/hicolor/scalable/apps/"$n".svg /usr/share/icons/Papirus/64x64/apps/"$n".svg /usr/share/pixmaps/"$n".svg; do [ -f "$f" ] && { echo "$f"; return 0; }; done; return 1; }; look "$1" || look "$3" || look "${1,,}" || look "${2,,}" || find /usr/share/icons /usr/share/pixmaps ~/.local/share/icons -iname "${2,,}.png" -o -iname "${2,,}.svg" 2>/dev/null | head -1', "_", AppSearch.guessIcon(root.appId), root.appId, DesktopEntries.heuristicLookup(root.appId)?.icon ?? ""]
        stdout: StdioCollector {
            onStreamFinished: root.iconFile = text.trim()
        }
    }
    ColorQuantizer {
        id: quantizer
        source: root.iconFile === "" ? "" : `file://${root.iconFile}`
        depth: 3
        rescaleSize: 48
    }
}
