pragma ComponentBehavior: Bound
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell

// The buddy page, after Claude Island / Vibe Notch: a list of conversations with what each is doing
// right now, and one tap into a conversation (the same as in the chat itself), where Claude's
// questions and approvals are answered too. Opening it goes straight to whatever needs you or works.
Item {
    id: root
    implicitHeight: (detail ? chatView.implicitHeight : listView.implicitHeight) + 12
    clip: true
    readonly property bool shown: visible && (GlobalStates.mediaControlsOpen || Buddy.request !== null)
    Binding {
        target: Buddy
        property: "watching"
        value: root.shown
    }
    property bool detail: false

    readonly property var request: Buddy.request
    readonly property bool asking: request !== null && (request.session === Buddy.target || !Buddy.recent[request.session])
    readonly property var questions: asking ? request.questions ?? [] : []
    readonly property var question: questions[step] ?? null
    readonly property bool planning: asking && request.tool === "ExitPlanMode"
    property int step: 0
    property var chosen: [] // Labels picked for this question
    property var answers: ({}) // question text -> answer, sent once the last one is answered
    readonly property var rows: [{ id: "", project: Translation.tr("Buddy"), entry: "buddy" }, ...Buddy.chats]
    readonly property var working: Buddy.chats.filter(c => ["work", "think"].includes(Buddy.sessions[c.id]?.mood ?? ""))

    // Where to land: what asks for you, else what is working, else the list
    function land() {
        if (request) {
            if (Buddy.recent[request.session]) Buddy.target = request.session;
            detail = true;
        } else if (working.length) {
            Buddy.target = working[0].id;
            detail = true;
        } else if (Buddy.busy) {
            Buddy.target = "";
            detail = true;
        } else {
            detail = false;
        }
    }
    onShownChanged: if (shown) land()
    onRequestChanged: {
        step = 0;
        chosen = [];
        answers = {};
        other.text = "";
        if (request) land();
    }
    function open(id: string) {
        Buddy.target = id;
        detail = true;
    }

    // What a conversation is doing: its colour, a word or two, and how long
    function status(id: string): var {
        if (request && (request.session === id || (id === "" && !Buddy.recent[request.session])))
            return { kind: "ask", color: "#FFB454", text: request.questions ? Translation.tr("Has a question for you") : request.tool === "ExitPlanMode" ? Translation.tr("Plan ready for you") : Translation.tr("Needs your OK") };
        if (id === "")
            return Buddy.busy ? { kind: "work", color: "#7DEFE6", text: Translation.tr("Thinking…") } : { kind: "idle", color: "#7DEFE6", text: Translation.tr("Your assistant, ask it anything") };
        const s = Buddy.sessions[id];
        if (!s) return { kind: "idle", color: "#5C5C5C", text: Translation.tr("Idle") };
        if (s.mood === "work" || s.mood === "think") return { kind: "work", color: "#6AB4FF", text: s.text, time: Buddy.clock((Buddy.now - s.started) / 1000) };
        if (s.mood === "done") return { kind: "done", color: "#8FE3A4", text: Translation.tr("Done") };
        if (s.mood === "error") return { kind: "error", color: "#FF9A8D", text: s.text };
        return { kind: "idle", color: "#5C5C5C", text: s.text || Translation.tr("Idle") };
    }

    function choose(label: string) {
        if (question.multiSelect) {
            chosen = chosen.includes(label) ? chosen.filter(l => l !== label) : [...chosen, label];
            return;
        }
        chosen = [label];
        next();
    }
    function next() {
        const text = [...chosen, other.text.trim()].filter(Boolean).join(", ");
        if (text === "") return;
        const all = Object.assign({}, answers);
        all[question.question] = text;
        answers = all;
        chosen = [];
        other.text = "";
        if (step + 1 < questions.length) step++;
        else Buddy.answer(answers);
    }
    function send() {
        if (field.text.trim() === "") return;
        Buddy.say(field.text);
        field.clear();
    }

    Connections {
        target: Buddy
        function onTalkRequested() {
            root.open("");
            field.forceActiveFocus();
        }
    }

    // ── The list ──
    ColumnLayout {
        id: listView
        width: parent.width - 16
        x: (root.detail ? -parent.width * 0.3 : 0) + 8
        y: 6
        opacity: root.detail ? 0 : 1
        visible: opacity > 0
        spacing: 2
        Behavior on x { NumberAnimation { duration: 380; easing.type: Easing.OutQuint } }
        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        RowLayout { // Who is around
            Layout.fillWidth: true
            Layout.bottomMargin: 6
            spacing: 10
            NotchIdle {
                Layout.preferredWidth: 64
                Layout.preferredHeight: 28
                unit: 1.35
                showText: false
                awake: root.shown && !root.detail
            }
            StyledText {
                Layout.fillWidth: true
                text: Buddy.chats.length === 0 ? Translation.tr("No Claude chats yet") : [Buddy.chats.length === 1 ? Translation.tr("1 chat") : Translation.tr("%1 chats").arg(Buddy.chats.length), root.working.length ? Translation.tr("%1 working").arg(root.working.length) : Translation.tr("all quiet")].join(" · ")
                font.weight: Font.DemiBold
                color: Appearance.colors.colSubtext
            }
        }

        Repeater {
            model: root.rows
            Rectangle {
                id: row
                required property var modelData
                required property int index
                readonly property var info: root.status(modelData.id)
                Layout.fillWidth: true
                implicitHeight: 54
                radius: 16
                color: tap.containsMouse ? "#161616" : "transparent"
                scale: tap.pressed ? 0.985 : 1
                Behavior on color { ColorAnimation { duration: 120 } }
                Behavior on scale { NumberAnimation { duration: 120 } }
                // Rows arrive one after another as the page opens
                opacity: root.shown ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 260 + row.index * 50; easing.type: Easing.OutCubic } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 12
                    NotchStatusMark { info: row.info }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        RowLayout {
                            spacing: 6
                            StyledText {
                                text: row.modelData.project
                                font.pixelSize: Appearance.font.pixelSize.normal
                                font.weight: Font.DemiBold
                                color: "white"
                            }
                            StyledText {
                                visible: row.modelData.entry !== "buddy"
                                text: row.modelData.entry === "claude-vscode" ? "VS Code" : Translation.tr("Terminal")
                                font.pixelSize: Appearance.font.pixelSize.smallest
                                color: "#6A6A6A"
                            }
                        }
                        StyledText {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: row.info.text
                            font.pixelSize: Appearance.font.pixelSize.small
                            color: row.info.kind === "idle" ? Appearance.colors.colSubtext : row.info.color
                        }
                    }
                    StyledText {
                        visible: (row.info.time ?? "") !== ""
                        text: row.info.time ?? ""
                        font.pixelSize: Appearance.font.pixelSize.small
                        font.features: ({ "tnum": 1 })
                        color: Appearance.colors.colSubtext
                    }
                    MaterialSymbol {
                        text: "chevron_right"
                        iconSize: 18
                        color: "#555555"
                    }
                }
                MouseArea {
                    id: tap
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.open(row.modelData.id)
                }
            }
        }
    }

    // ── A conversation ──
    ColumnLayout {
        id: chatView
        readonly property var info: root.status(Buddy.target)
        width: parent.width - 16
        x: (root.detail ? 0 : parent.width * 0.3) + 8
        y: 6
        opacity: root.detail ? 1 : 0
        visible: opacity > 0
        spacing: 10
        Behavior on x { NumberAnimation { duration: 380; easing.type: Easing.OutQuint } }
        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

        RowLayout { // Back, who, and what it is doing
            Layout.fillWidth: true
            spacing: 8
            NotchButton {
                implicitWidth: 32
                implicitHeight: 32
                symbol: "chevron_left"
                Accessible.name: Translation.tr("All chats")
                onClicked: root.detail = false
            }
            NotchStatusMark { info: chatView.info }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: Buddy.chat ? Buddy.chat.project : Translation.tr("Buddy")
                    font.pixelSize: Appearance.font.pixelSize.large
                    font.weight: Font.Bold
                    color: "white"
                }
                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: chatView.info.kind === "work" ? [Translation.tr("Working"), chatView.info.time ?? ""].filter(Boolean).join(" · ") : chatView.info.text // The step itself shows under the conversation
                    font.pixelSize: Appearance.font.pixelSize.small
                    color: chatView.info.kind === "idle" ? Appearance.colors.colSubtext : chatView.info.color
                }
            }
            NotchButton {
                visible: Buddy.chat?.entry === "claude-vscode"
                implicitHeight: 32
                symbol: "open_in_new"
                Accessible.name: Translation.tr("Open in VS Code")
                onClicked: Quickshell.execDetached(["code", "--open-url", `vscode://anthropic.claude-code/open?session=${Buddy.chat.id}`])
            }
            NotchButton {
                visible: Buddy.chat === null && Buddy.busy
                implicitHeight: 32
                symbol: "stop"
                Accessible.name: Translation.tr("Stop")
                onClicked: Buddy.stop()
            }
            NotchButton {
                visible: Buddy.chat === null && !Buddy.busy && Buddy.messages.length > 0
                implicitHeight: 32
                symbol: "delete_sweep"
                Accessible.name: Translation.tr("Start over")
                onClicked: Buddy.forget()
            }
        }

        // Claude's question, as tappable answers
        ColumnLayout {
            visible: root.question !== null
            Layout.fillWidth: true
            spacing: 8
            RowLayout {
                spacing: 8
                StyledText {
                    Layout.fillWidth: true
                    text: root.question?.question ?? ""
                    wrapMode: Text.Wrap
                    font.weight: Font.Medium
                    color: "white"
                }
                Row { // Progress through several questions
                    visible: root.questions.length > 1
                    spacing: 4
                    Repeater {
                        model: root.questions.length
                        Rectangle {
                            required property int index
                            width: index === root.step ? 16 : 6
                            height: 6
                            radius: 3
                            color: index <= root.step ? "#FFB454" : "#333333"
                            Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                        }
                    }
                }
            }
            GridLayout {
                Layout.fillWidth: true
                columns: (root.question?.options?.length ?? 0) > 2 ? 2 : 1
                columnSpacing: 8
                rowSpacing: 8
                Repeater {
                    model: root.question?.options ?? []
                    Rectangle {
                        id: option
                        required property var modelData
                        required property int index
                        readonly property bool picked: root.chosen.includes(modelData.label)
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1 // Equal columns
                        implicitHeight: words.implicitHeight + 18
                        radius: 14
                        color: picked ? Qt.alpha("#FFB454", 0.16) : pick.containsMouse ? "#1E1E1E" : "#141414"
                        border.width: 1
                        border.color: picked ? "#FFB454" : "#242424"
                        scale: pick.pressed ? 0.97 : 1
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Behavior on scale { NumberAnimation { duration: 120 } }
                        ColumnLayout {
                            id: words
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: 11
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2
                            RowLayout {
                                spacing: 8
                                Rectangle {
                                    implicitWidth: 20
                                    implicitHeight: 20
                                    radius: root.question?.multiSelect ? 6 : 10
                                    color: option.picked ? "#FFB454" : "#262626"
                                    StyledText {
                                        anchors.centerIn: parent
                                        visible: !option.picked
                                        text: option.index + 1
                                        font.pixelSize: Appearance.font.pixelSize.smallest
                                        font.weight: Font.Bold
                                        color: Appearance.colors.colSubtext
                                    }
                                    MaterialSymbol {
                                        anchors.centerIn: parent
                                        visible: option.picked
                                        text: "check"
                                        iconSize: 15
                                        color: "#1A1208"
                                    }
                                }
                                StyledText {
                                    Layout.fillWidth: true
                                    text: option.modelData.label
                                    wrapMode: Text.Wrap
                                    font.weight: Font.DemiBold
                                    color: "white"
                                }
                            }
                            StyledText {
                                Layout.fillWidth: true
                                Layout.leftMargin: 28
                                visible: text !== ""
                                text: option.modelData.description ?? ""
                                wrapMode: Text.Wrap
                                maximumLineCount: 3
                                elide: Text.ElideRight
                                font.pixelSize: Appearance.font.pixelSize.small
                                color: Appearance.colors.colSubtext
                            }
                        }
                        MouseArea {
                            id: pick
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.choose(option.modelData.label)
                        }
                    }
                }
            }
            RowLayout {
                spacing: 6
                ToolbarTextField {
                    id: other
                    Layout.fillWidth: true
                    implicitHeight: 36
                    leftPadding: 14
                    placeholderText: Translation.tr("Something else… (Enter to send)")
                    background: Rectangle {
                        radius: 18
                        color: other.activeFocus ? Appearance.colors.colLayer2 : "#1A1A1A"
                    }
                    onPressed: GlobalStates.mediaControlsOpen = true
                    onActiveFocusChanged: if (activeFocus) GlobalStates.mediaControlsOpen = true
                    onAccepted: root.next()
                }
                NotchButton {
                    symbol: "schedule"
                    caption: Translation.tr("Later")
                    onClicked: Buddy.answer("later")
                }
                NotchButton {
                    visible: root.question?.multiSelect ?? false
                    enabled: root.chosen.length > 0 || other.text.trim() !== ""
                    toggled: true
                    colBackgroundToggled: "#FFB454"
                    colBackgroundToggledHover: "#FFC57A"
                    contentColor: "#1A1208"
                    symbol: root.step + 1 < root.questions.length ? "arrow_forward" : "send"
                    caption: root.step + 1 < root.questions.length ? Translation.tr("Next") : Translation.tr("Send")
                    onClicked: root.next()
                }
            }
        }

        // A command to OK, or a plan to approve
        ColumnLayout {
            visible: root.asking && root.question === null
            Layout.fillWidth: true
            spacing: 10
            StyledText {
                Layout.fillWidth: true
                text: root.planning ? Translation.tr("Claude's plan") : root.request?.said || Translation.tr("Claude wants to use %1").arg(root.request?.tool ?? "")
                font.weight: Font.Medium
                color: "white"
            }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Math.min(detailText.implicitHeight + 20, root.planning ? 230 : 110)
                radius: 14
                color: "#121212"
                border.width: 1
                border.color: "#222222"
                clip: true
                Flickable {
                    anchors.fill: parent
                    anchors.margins: 10
                    contentHeight: detailText.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds
                    StyledText {
                        id: detailText
                        width: parent.width
                        text: root.request?.detail ?? ""
                        textFormat: root.planning ? Text.MarkdownText : Text.PlainText
                        wrapMode: root.planning ? Text.Wrap : Text.WrapAnywhere
                        font.family: root.planning ? Appearance.font.family.main : Appearance.font.family.monospace
                        font.pixelSize: Appearance.font.pixelSize.small
                        color: "white"
                    }
                }
            }
            RowLayout {
                spacing: 6
                NotchButton {
                    toggled: true
                    colBackgroundToggled: "#FFB454"
                    colBackgroundToggledHover: "#FFC57A"
                    contentColor: "#1A1208"
                    symbol: "check"
                    caption: root.planning ? Translation.tr("Approve") : Translation.tr("Allow")
                    onClicked: Buddy.answer("allow")
                }
                NotchButton {
                    symbol: root.planning ? "edit_note" : "block"
                    caption: root.planning ? Translation.tr("Keep planning") : Translation.tr("Deny")
                    onClicked: Buddy.answer("deny")
                }
                Item { Layout.fillWidth: true }
                NotchButton {
                    symbol: "schedule"
                    caption: Translation.tr("Later")
                    onClicked: Buddy.answer("later")
                }
            }
        }

        // The conversation, as in the chat: your words in pills, Claude's as plain text
        ListView {
            id: talk
            visible: !root.asking
            Layout.fillWidth: true
            Layout.preferredHeight: 250
            clip: true
            spacing: 12
            boundsBehavior: Flickable.StopAtBounds
            model: ScriptModel {
                values: Buddy.messages
            }
            onCountChanged: Qt.callLater(positionViewAtEnd)
            onVisibleChanged: if (visible) Qt.callLater(positionViewAtEnd)
            delegate: Item {
                id: message
                required property var modelData
                readonly property bool mine: modelData.mine
                width: talk.width
                implicitHeight: (mine ? pill.height : reply.implicitHeight) + (note.visible ? note.height + 3 : 0)
                Rectangle {
                    id: pill
                    visible: message.mine
                    anchors.right: parent.right
                    width: Math.min(said.implicitWidth + 28, talk.width * 0.78)
                    height: said.implicitHeight + 16
                    radius: 18
                    color: "#262626"
                    opacity: message.modelData.pending ? 0.55 : 1
                    StyledText {
                        id: said
                        x: 14
                        y: 8
                        width: Math.min(implicitWidth, talk.width * 0.78 - 28)
                        text: message.mine ? message.modelData.text : ""
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        color: "white"
                    }
                }
                StyledText {
                    id: reply
                    visible: !message.mine
                    width: talk.width - 8
                    text: message.mine ? "" : message.modelData.text
                    wrapMode: Text.Wrap
                    textFormat: Text.MarkdownText // Claude writes markdown
                    color: "#ECECEC"
                    onLinkActivated: link => Qt.openUrlExternally(link)
                }
                StyledText {
                    id: note
                    visible: message.modelData.pending ?? false
                    anchors.right: parent.right
                    anchors.top: pill.bottom
                    anchors.topMargin: 3
                    text: Buddy.chat?.entry === "claude-vscode" ? Translation.tr("Ready in VS Code: press Enter there") : Translation.tr("Copied: paste it into that terminal")
                    font.pixelSize: Appearance.font.pixelSize.smallest
                    color: Appearance.colors.colSubtext
                }
            }
            footer: Item { // Live: what it is doing this second
                width: talk.width
                height: chatView.info.kind === "work" ? 34 : 0
                visible: height > 0
                RowLayout {
                    y: 12
                    width: parent.width
                    spacing: 8
                    StyledText {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: chatView.info.text
                        font.pixelSize: Appearance.font.pixelSize.small
                        color: chatView.info.color
                    }
                }
            }
        }
        Item { // Nothing said yet: sits over the empty conversation
            visible: !root.asking && talk.count === 0 && chatView.info.kind !== "work"
            Layout.fillWidth: true
            Layout.preferredHeight: 0
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: -170
                spacing: 6
                MaterialSymbol {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Buddy.chat ? "forum" : "waving_hand"
                    iconSize: 28
                    color: "#444444"
                }
                StyledText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Buddy.chat ? Translation.tr("Nothing here yet") : Translation.tr("Ask about your screen, music, volume, apps…")
                    color: Appearance.colors.colSubtext
                }
            }
        }

        RowLayout { // Say something
            visible: !root.asking
            Layout.fillWidth: true
            spacing: 6
            ToolbarTextField {
                id: field
                Layout.fillWidth: true
                implicitHeight: 40
                leftPadding: 16
                enabled: !Buddy.busy
                placeholderText: Buddy.listening ? Translation.tr("Listening… speak now") : Buddy.hearing ? Translation.tr("Getting that…") : Buddy.chat ? Translation.tr("Reply to %1 (opens it ready to send)").arg(Buddy.chat.project) : Buddy.busy ? Translation.tr("Thinking…") : Translation.tr("Ask your buddy")
                background: Rectangle {
                    radius: 20
                    color: field.activeFocus ? "#1E1E1E" : "#161616"
                    border.width: 1
                    border.color: field.activeFocus ? "#3A3A3A" : "#202020"
                }
                onPressed: GlobalStates.mediaControlsOpen = true // Stay open while typing, even before the keyboard arrives
                onActiveFocusChanged: if (activeFocus) GlobalStates.mediaControlsOpen = true
                onAccepted: root.send()
                Keys.onEscapePressed: GlobalStates.mediaControlsOpen = false
            }
            NotchButton {
                visible: field.text.trim() !== ""
                toggled: true
                colBackgroundToggled: "#ECECEC"
                colBackgroundToggledHover: "white"
                contentColor: "#111111"
                symbol: Buddy.chat ? "open_in_new" : "arrow_upward"
                Accessible.name: Buddy.chat ? Translation.tr("Open the chat with this ready to send") : Translation.tr("Send")
                onClicked: root.send()
            }
            NotchButton {
                visible: field.text.trim() === ""
                symbol: Buddy.listening ? "send" : "mic"
                toggled: Buddy.listening
                colBackgroundToggled: "#C9A7FF"
                colBackgroundToggledHover: "#D7BEFF"
                contentColor: toggled ? "#1A1026" : Appearance.colors.colOnLayer1
                enabled: !Buddy.busy && !Buddy.hearing
                Accessible.name: Buddy.listening ? Translation.tr("Send what I said") : Translation.tr("Talk with your voice")
                onClicked: Buddy.listen()
            }
        }
    }
}
