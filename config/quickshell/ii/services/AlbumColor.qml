pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common
import QtQuick
import Quickshell
import Quickshell.Io

/**
 * The liveliest colour of the playing album's cover, light enough to stand out on black.
 */
Singleton {
    id: root
    readonly property string url: MprisController.activePlayer?.trackArtUrl ?? ""
    readonly property string file: `${Directories.coverArt}/${Qt.md5(url)}`
    property string ready: "" // Address of the downloaded cover
    // What to show: the downloaded copy (which retries when offline), never a stale cover from the last song
    readonly property string cover: /^https?:/.test(url) ? (ready.endsWith(Qt.md5(url)) ? ready : "") : url
    readonly property color accent: {
        let best = null;
        for (const c of quantizer.colors) {
            if (!best || c.hsvSaturation * c.hsvValue > best.hsvSaturation * best.hsvValue) best = c;
        }
        if (!best || best.hsvSaturation < 0.12) return best ? "#E8E8E8" : Appearance.colors.colPrimary; // A grey cover stays grey
        return Qt.hsla(best.hslHue, Math.min(0.85, Math.max(0.5, best.hslSaturation)), 0.72, 1);
    }

    onUrlChanged: {
        if (/^https?:/.test(url)) settle.restart(); // Other properties may not have caught up yet
        else ready = url;
    }
    Timer { // Also lets the shell empty the cover folder first when it starts
        id: settle
        interval: 700
        onTriggered: {
            download.running = false;
            download.running = true;
        }
    }
    Timer {
        id: retryCover
        interval: 5000
        onTriggered: settle.triggered()
    }
    Component.onCompleted: urlChanged()
    Process {
        id: download
        property string target
        command: ["bash", "-c", 'mkdir -p "${2%/*}"; [ -s "$2" ] || { curl -sSfL --max-time 20 "$1" -o "$2.part" && mv "$2.part" "$2"; }', "_", root.url, root.file]
        onStarted: target = root.file
        onExited: code => {
            if (code === 0 && target === root.file) root.ready = Qt.resolvedUrl(`file://${target}`);
            else if (target === root.file) retryCover.restart(); // Offline: try again
        }
    }
    ColorQuantizer {
        id: quantizer
        source: root.ready
        depth: 3
        rescaleSize: 64
    }
}
