pragma Singleton
pragma ComponentBehavior: Bound

import qs
import qs.modules.common
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

/**
 * The notch buddy. Claude Code tells it what it is doing through its hooks (scripts/buddy),
 * and it talks to Claude for you, with a short list of safe things it may do on the laptop.
 */
Singleton {
    id: root
    readonly property string home: `${Quickshell.env("HOME")}/.local/share/buddy` // Its own folder, so its chats never mix with real projects
    readonly property string answers: `${Quickshell.env("XDG_RUNTIME_DIR")}/buddy`
    property var sessions: ({}) // Claude Code session id -> { mood, text, project, started, until }
    property var request: null // { id, tool, detail, said, questions, project }: Claude waits for an OK or an answer
    property var recent: ({}) // Claude Code chats seen lately: session id -> { id, cwd, project, transcript, entry, at }
    readonly property var chats: Object.values(recent).sort((a, b) => b.at - a.at).slice(0, 4)
    property string target: "" // Who you talk to: "" is the buddy itself, otherwise one of those chats
    readonly property var chat: recent[target] ?? null
    readonly property bool targetBusy: chat !== null && ["work", "think"].includes(sessions[target]?.mood ?? "")
    property var history: ({}) // target -> [{ mine, text }]
    property var feed: [] // The picked chat as it is: its prompts and replies, read from its transcript
    readonly property var messages: target === "" ? history[""] ?? [] : [...feed, ...(history[target] ?? [])]
    property string asked: "" // The target of the question on its way
    property bool busy: false
    property string chatId: ""
    property bool loved: false
    property real now: Date.now()
    signal talkRequested

    readonly property var rank: ({ error: 0, work: 1, think: 2, done: 3 })
    readonly property var current: Object.values(sessions).sort((a, b) => rank[a.mood] - rank[b.mood] || b.started - a.started)[0] ?? null
    readonly property bool active: request !== null || listening || hearing || busy || current !== null
    readonly property string mood: request ? "ask" : listening || hearing ? "listen" : loved ? "love" : busy ? "think" : current?.mood ?? "idle"
    readonly property string text: request ? (request.questions ? Translation.tr("Claude has a question") : request.tool === "ExitPlanMode" ? Translation.tr("Claude has a plan") : Translation.tr("Can I run this?")) : listening ? Translation.tr("Listening… Super+Space to send") : hearing ? Translation.tr("Getting that") : busy ? Translation.tr("Thinking") : current?.text ?? ""
    readonly property string elapsed: current && (current.mood === "work" || current.mood === "think") ? clock((now - current.started) / 1000) : current?.project ?? ""
    readonly property color accent: ({ ask: "#FFB454", work: "#6AB4FF", done: "#8FE3A4", error: "#FF9A8D", love: "#FF7AA8", listen: "#C9A7FF" })[mood] ?? "#7DEFE6" // Aqua, like a robot face

    function clock(seconds: real): string {
        const s = Math.max(0, Math.floor(seconds));
        return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`;
    }

    function describe(tool: string, detail: string): string {
        const verb = ({ Bash: "Running", Edit: "Editing", MultiEdit: "Editing", Write: "Writing", NotebookEdit: "Editing", Read: "Reading", Grep: "Searching", Glob: "Looking for files", WebSearch: "Searching the web", WebFetch: "Reading a web page", Task: "Asking a helper", Agent: "Asking a helper", TodoWrite: "Planning" })[tool] ?? tool;
        return detail ? `${verb} ${detail}` : verb;
    }

    // From scripts/buddy/hook.sh: one small JSON object per hook
    function event(json: string) {
        let e;
        try {
            e = JSON.parse(json);
        } catch (error) {
            return;
        }
        if (!e.session || (e.cwd === home && !e.event.startsWith("Permission"))) return; // Its own chats show in the page, but it asks like any other
        const all = Object.assign({}, sessions);
        const was = all[e.session];
        const project = `${e.cwd ?? ""}`.split("/").pop();
        if (e.cwd && e.cwd !== home && e.session !== "-") {
            const seen = Object.assign({}, recent);
            if (e.event === "SessionEnd") delete seen[e.session];
            else seen[e.session] = { id: e.session, cwd: e.cwd, project, transcript: e.transcript || seen[e.session]?.transcript || "", entry: e.entry || seen[e.session]?.entry || "cli", at: Date.now() };
            recent = seen;
            if (!seen[target]) target = "";
        }
        const set = (mood, text, keep) => all[e.session] = { mood, text, project, started: was?.started ?? Date.now(), until: keep ? Date.now() + keep : 0 };
        switch (e.event) {
        case "UserPromptSubmit":
            all[e.session] = { mood: "think", text: Translation.tr("Thinking"), project, started: Date.now(), until: 0 };
            break;
        case "PreToolUse":
            set("work", (e.said || describe(e.tool ?? "", e.detail ?? "")), 0);
            break;
        case "Notification":
            if (e.kind === "permission_prompt") set("work", Translation.tr("Waiting for you in the terminal"), 0);
            break;
        case "Stop":
            set("done", Translation.tr("Done"), 8000);
            break;
        case "StopFailure":
            set("error", e.message || Translation.tr("Stopped with an error"), 60000);
            break;
        case "SessionEnd":
            delete all[e.session];
            break;
        case "PermissionRequest":
            request = { id: e.id, tool: e.tool ?? "", detail: e.detail ?? "", said: e.said ?? "", questions: e.questions?.length ? e.questions : null, project, session: e.session };
            if (recent[e.session]) target = e.session; // Show it beside the chat that asks
            break;
        case "PermissionDone": // Answered in the terminal, or the hook gave up
            if (request?.id === e.id) request = null;
            break;
        }
        sessions = all;
        if (e.session === target && watching && !mirror.running) mirror.start(); // Throttled, not postponed: busy chats still update
    }

    // Reads the picked chat's transcript, so the notch shows the same conversation as the chat itself
    // Only read while the page is on screen: starting a program stalls the shell for a frame,
    // so it never runs mid-animation (the timer waits out the notch opening) nor while closed
    property bool watching: false
    onWatchingChanged: if (watching) mirror.restart()
    onTargetChanged: {
        feed = [];
        mirror.restart();
    }
    Timer {
        id: mirror
        interval: 400 // Also lets Claude Code finish writing the transcript after a hook
        onTriggered: if (root.watching && root.chat?.transcript) {
            reader.running = false;
            reader.running = true;
        }
    }
    Process {
        id: reader
        command: ["sh", "-c", `tail -n 1500 "$1" | jq -c -s '[.[] | select((.type == "user" or .type == "assistant") and (.isSidechain | not)) | {mine: (.type == "user"), text: (.message.content | if type == "string" then [.] else [.[] | select(.type == "text") | .text] end | map(select(startswith("<") | not)) | join("\n\n"))} | select(.text != "")] | .[-24:] | map(.text |= .[0:1500])'`, "sh", root.chat?.transcript ?? ""]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.feed = JSON.parse(text);
                    // What was handed over shows up in the chat itself now
                    const sent = root.history[root.target] ?? [];
                    if (sent.length && root.feed.some(m => m.mine && sent.some(s => s.text === m.text))) root.history = Object.assign({}, root.history, { [root.target]: [] });
                } catch (error) {}
            }
        }
    }

    // allow, deny, or later (Claude then asks in the terminal as usual); for questions, a { question: answer } object
    function answer(decision: var) {
        if (!request) return;
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && printf %s "$3" > "$1/$2"', "sh", answers, request.id, typeof decision === "string" ? decision : JSON.stringify(decision)]);
        request = null;
    }

    function pet() {
        loved = true;
        loveTimer.restart();
    }
    Timer {
        id: loveTimer
        interval: 2500
        onTriggered: root.loved = false
    }

    Timer { // Clocks, and forgets sessions that ended or went quiet
        interval: 1000
        repeat: true
        running: Object.keys(root.sessions).length > 0
        onTriggered: {
            root.now = Date.now();
            const old = Object.entries(root.sessions).filter(([, s]) => (s.until > 0 && s.until < root.now) || root.now - s.started > 3 * 3600000);
            if (old.length === 0) return;
            const all = Object.assign({}, root.sessions);
            old.forEach(([id]) => delete all[id]);
            root.sessions = all;
        }
    }

    // Talking
    readonly property list<string> allowed: ["Bash(wpctl *)", "Bash(brightnessctl *)", "Bash(playerctl *)", "Bash(gtk-launch *)", "Bash(qs -c ii ipc call *)", "Bash(qs -c ii ipc show)", "Bash(nmcli radio *)", "Bash(notify-send *)", "Bash(xdg-open https://*)", "Bash(hyprctl clients *)", "Bash(hyprctl activewindow *)", "Bash(date *)", "WebSearch", "WebFetch", "Read", "Glob", "Grep"]
    readonly property string character: "You are Buddy, a playful little pair of eyes living in the notch of the user's Arch Linux laptop (Hyprland and the Quickshell 'ii' shell). Reply in one to three short sentences of plain text, no markdown, warm and a little funny. You may act on the laptop only with: wpctl (volume, e.g. wpctl set-volume @DEFAULT_AUDIO_SINK@ 40%), brightnessctl (brightness, e.g. brightnessctl set 60%), playerctl (music), gtk-launch <desktop id> (open apps; find ids with Glob in /usr/share/applications and ~/.local/share/applications), nmcli radio wifi on|off, notify-send, xdg-open https://... (open a web page), qs -c ii ipc show and qs -c ii ipc call <target> <function> (the shell: screenshots, lock, music, and more), hyprctl clients / hyprctl activewindow (to see windows). You can search and read the web. Anything else (deleting, installing, sending messages, changing files or settings) first asks the user with Allow / Not now in the notch: only try it when they clearly asked for it, and if it is refused say so kindly."

    function uuid(): string {
        return "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx".replace(/[xy]/g, c => (c === "x" ? Math.random() * 16 | 0 : (Math.random() * 4 | 0) + 8).toString(16));
    }

    function add(to: string, message: var) {
        history = Object.assign({}, history, { [to]: [...(history[to] ?? []), message].slice(-30) });
    }

    function say(words: string) {
        const text = words.trim();
        if (text === "" || busy) return;
        if (chat) { // Claude Code only takes messages typed by you, so open that chat with the words ready to send
            handOff(text);
            return;
        }
        asked = target;
        add(asked, { mine: true, text });
        // No input on stdin, or claude waits 3 s for it before starting
        const run = 'mkdir -p "$0" && cd "$0" && exec claude "$@" < /dev/null';
        {
            const window = ToplevelManager.activeToplevel;
            const context = window ? `[The user is looking at: ${window.appId} - ${window.title}]\n` : "";
            const resume = chatId !== "";
            if (!resume) chatId = uuid();
            talk.command = ["sh", "-c", run, home, "-p", context + text, "--output-format", "text", "--append-system-prompt", character, resume ? "--resume" : "--session-id", chatId, "--allowedTools", ...allowed];
        }
        busy = true;
        talk.running = true;
    }
    function handOff(text: string) {
        add(target, { mine: true, text, pending: true });
        Quickshell.execDetached(["wl-copy", "--", text]); // For a chat that is already open: Ctrl+V there
        if (chat.entry === "claude-vscode")
            Quickshell.execDetached(["code", "--open-url", `vscode://anthropic.claude-code/open?session=${chat.id}&prompt=${encodeURIComponent(text)}`]);
        else
            Quickshell.execDetached(["notify-send", "-a", "Buddy", Translation.tr("Copied for %1").arg(chat.project), Translation.tr("Paste it into that terminal with Ctrl+Shift+V")]);
    }
    function stop() { // Gives up on a reply that takes too long
        if (talk.running) talk.signal(15);
    }
    Timer {
        running: root.busy
        interval: 180000
        onTriggered: root.stop()
    }
    function forget() {
        if (busy) return;
        history = Object.assign({}, history, { [target]: [] });
        if (target === "") chatId = "";
    }
    Process {
        id: talk
        stdout: StdioCollector {
            id: reply
        }
        stderr: StdioCollector {
            id: trouble
        }
        onExited: code => {
            const text = reply.text.trim();
            root.add(root.asked, { mine: false, text: code === 0 && text !== "" ? text : Translation.tr("I couldn't reach Claude: %1").arg(trouble.text.trim().split("\n").filter(line => !line.startsWith("Warning")).pop() || code) });
            root.busy = false;
        }
    }

    // Listening: the microphone records until asked to stop (or 20 s), then Voxtype turns it into words
    property bool listening: false
    property bool hearing: false // Turning the recording into words
    property real level: 0 // Shown as the eyes pulsing
    readonly property string recording: `${answers}/voice.wav`
    SequentialAnimation on level {
        running: root.listening
        loops: Animation.Infinite
        NumberAnimation { to: 1; duration: 260; easing.type: Easing.OutQuad }
        NumberAnimation { to: 0.2; duration: 340; easing.type: Easing.InQuad }
    }
    function listen() {
        if (busy || hearing) return;
        if (listening) {
            recorder.signal(2); // pw-record closes the file properly on Ctrl+C
            return;
        }
        recorder.command = ["sh", "-c", 'mkdir -p "$(dirname "$0")" && exec pw-record --rate 16000 --channels 1 --format s16 "$0"', recording];
        listening = true;
        recorder.running = true;
        limit.restart();
    }
    Timer {
        id: limit
        interval: 20000
        onTriggered: if (root.listening) recorder.signal(2)
    }
    Process {
        id: recorder
        onExited: {
            root.listening = false;
            root.hearing = true;
            transcriber.running = true;
        }
    }
    Process {
        id: transcriber
        command: ["voxtype", "-q", "transcribe", root.recording]
        stdout: StdioCollector {
            id: heard
        }
        onExited: code => {
            root.hearing = false;
            const words = heard.text.split("\n").filter(line => line.trim() !== "" && !/^\s*(\x1b|\[|\d{4}-\d\d-\d\dT|Loading audio file|Audio format|Processing \d|whisper_|ggml_)/.test(line)).join(" ").trim();
            if (code === 0 && words !== "") root.say(words);
            else root.add(root.target, { mine: false, text: code === 0 ? Translation.tr("I didn't catch that. Try again?") : Translation.tr("Voice isn't working: Voxtype failed") });
        }
    }

    IpcHandler {
        target: "buddy"
        function event(json: string): void {
            root.event(json);
        }
        function talk(): void {
            GlobalStates.notchPage = "buddy";
            GlobalStates.mediaControlsOpen = true;
            root.talkRequested();
        }
        function voice(): void { // "listen" is taken by the ipc command line
            GlobalStates.notchPage = "buddy";
            GlobalStates.mediaControlsOpen = true;
            root.listen();
        }
        function pet(): void {
            root.pet();
        }
    }
}
