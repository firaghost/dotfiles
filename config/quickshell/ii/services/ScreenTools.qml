pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

/**
 * Screen tools that can be started from the notch, and whether a recording is going.
 */
Singleton {
    id: root
    property bool recording: false
    property real since: 0
    readonly property string elapsed: `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, "0")}`
    property int seconds: 0
    onRecordingChanged: since = Date.now()

    function screenshot() { region("screenshot"); }
    function copyText() { region("ocr"); }
    function region(action: string) {
        Quickshell.execDetached(["qs", "-p", Quickshell.shellPath(""), "ipc", "call", "region", action]);
    }
    function pickColour() {
        Quickshell.execDetached(["hyprpicker", "-a"]);
    }
    function clipboard() {
        Hyprland.dispatch(`hl.dsp.global("quickshell:overviewClipboardToggle")`);
    }
    function toggleRecording() {
        Quickshell.execDetached([Directories.recordScriptPath]);
    }

    Timer { // The recorder runs on its own, and can be started with a shortcut too
        interval: root.recording ? 1000 : 3000
        repeat: true
        running: true
        onTriggered: {
            recorder.running = true;
            root.seconds = Math.floor((Date.now() - root.since) / 1000);
        }
    }
    Process {
        id: recorder
        command: ["pgrep", "-x", "wf-recorder"]
        onExited: code => root.recording = code === 0
    }
}
