pragma ComponentBehavior: Bound
import qs
import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts
import Quickshell

// Focus page: pick one task and start. While it runs only that task is left on the page
Item {
    id: root
    implicitHeight: Math.max(ring.implicitHeight, side.implicitHeight) + 20

    CircularProgress {
        id: ring
        x: 14
        anchors.verticalCenter: parent.verticalCenter
        implicitSize: 148
        lineWidth: 9
        value: FocusMode.left
        colPrimary: FocusMode.accent
        colSecondary: Appearance.colors.colLayer2
        scale: ringArea.pressed ? 0.97 : 1
        Column {
            anchors.centerIn: parent
            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: FocusMode.timeLeft
                font.pixelSize: 32
                font.weight: Font.DemiBold
                font.features: ({ "tnum": 1 })
                color: Appearance.colors.colOnLayer1
            }
            Row { // Rounds until the long break
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 5
                Repeater {
                    model: TimerService.cyclesBeforeLongBreak
                    Rectangle {
                        required property int index
                        width: index === TimerService.pomodoroCycle ? 16 : 6
                        height: 6
                        radius: 3
                        color: index <= TimerService.pomodoroCycle ? FocusMode.accent : Appearance.colors.colLayer2
                    }
                }
            }
        }
        MouseArea {
            id: ringArea
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: TimerService.togglePomodoro()
        }
    }

    Column {
        id: side
        anchors {
            left: ring.right
            leftMargin: 26
            right: parent.right
            rightMargin: 8
            verticalCenter: parent.verticalCenter
        }
        spacing: 12

        Column { // Running: just the task
            visible: FocusMode.running
            width: parent.width
            spacing: 4
            StyledText {
                text: FocusMode.onBreak ? Translation.tr("Well done. Look away from the screen for a bit") : Translation.tr("Now, until %1").arg(Qt.locale().toString(new Date(Date.now() + TimerService.pomodoroSecondsLeft * 1000), "h:mm"))
                font.pixelSize: Appearance.font.pixelSize.small
                color: FocusMode.accent
            }
            StyledText {
                width: parent.width
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                text: FocusMode.task?.content ?? Translation.tr("Deep work")
                font.pixelSize: 24
                font.weight: Font.DemiBold
                color: Appearance.colors.colOnLayer1
            }
        }
        Row {
            visible: FocusMode.running
            spacing: 6
            NotchButton {
                visible: FocusMode.task !== null
                toggled: true
                symbol: "check"
                caption: Translation.tr("Finished it")
                onClicked: FocusMode.finish(FocusMode.task)
            }
            NotchButton {
                visible: !FocusMode.onBreak
                symbol: "pause"
                caption: Translation.tr("Pause")
                onClicked: TimerService.togglePomodoro()
            }
            NotchButton {
                visible: FocusMode.onBreak
                symbol: "skip_next"
                caption: Translation.tr("Skip break")
                onClicked: TimerService.skipLap()
            }
            NotchButton {
                symbol: "stop"
                caption: Translation.tr("End")
                onClicked: TimerService.resetPomodoro()
            }
        }

        Column { // Not running: choose what to do
            visible: !FocusMode.running
            width: parent.width
            spacing: 2
            Repeater {
                model: FocusMode.running ? [] : FocusMode.tasks.slice(0, 4)
                RippleButton {
                    id: row
                    required property var modelData
                    readonly property bool chosen: FocusMode.task?.index === modelData.index
                    width: parent.width
                    implicitHeight: 34
                    buttonRadius: 12
                    colBackground: chosen ? Appearance.colors.colLayer2 : "transparent"
                    onClicked: FocusMode.choose(modelData)
                    contentItem: RowLayout {
                        spacing: 4
                        RippleButton {
                            implicitWidth: 30
                            implicitHeight: 30
                            buttonRadius: 15
                            Accessible.name: Translation.tr("Done: %1").arg(row.modelData.content)
                            onClicked: FocusMode.finish(row.modelData)
                            contentItem: Item {
                                MaterialSymbol {
                                    anchors.centerIn: parent
                                    text: parent.parent.hovered ? "check_circle" : "radio_button_unchecked"
                                    iconSize: 18
                                    color: Appearance.colors.colPrimary
                                }
                            }
                        }
                        StyledText {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: row.modelData.content
                            font.weight: row.chosen ? Font.DemiBold : Font.Normal
                            color: row.chosen ? Appearance.colors.colOnLayer1 : Appearance.colors.colSubtext
                        }
                        StyledText {
                            visible: row.chosen
                            Layout.rightMargin: 12
                            text: Translation.tr("Up next")
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: Appearance.colors.colPrimary
                        }
                    }
                }
            }
            ToolbarTextField {
                id: field
                width: parent.width
                implicitHeight: 34
                leftPadding: 12
                placeholderText: FocusMode.tasks.length > 4 ? Translation.tr("Add a task (%1 more waiting)").arg(FocusMode.tasks.length - 4) : Translation.tr("Add a task")
                background: Rectangle {
                    radius: 12
                    color: field.activeFocus ? Appearance.colors.colLayer2 : "transparent"
                }
                onActiveFocusChanged: if (activeFocus) GlobalStates.mediaControlsOpen = true // Stay open while typing
                onAccepted: {
                    if (text.trim() === "") return;
                    Todo.addTask(text.trim());
                    clear();
                }
                Keys.onEscapePressed: GlobalStates.mediaControlsOpen = false
            }
        }
        RowLayout {
            visible: !FocusMode.running
            width: parent.width
            spacing: 6
            NotchButton {
                toggled: true
                symbol: "play_arrow"
                caption: FocusMode.started ? Translation.tr("Continue") : Translation.tr("Focus")
                onClicked: TimerService.togglePomodoro()
            }
            Repeater {
                model: FocusMode.started ? [] : [15, 25, 45, 60]
                NotchButton {
                    required property int modelData
                    implicitWidth: 40
                    caption: `${modelData}`
                    contentColor: TimerService.focusTime === modelData * 60 ? Appearance.colors.colPrimary : Appearance.colors.colSubtext
                    onClicked: {
                        Config.options.time.pomodoro.focus = modelData * 60;
                        TimerService.resetPomodoro();
                    }
                }
            }
            NotchButton {
                visible: FocusMode.started
                symbol: "stop"
                caption: Translation.tr("End")
                onClicked: TimerService.resetPomodoro()
            }
            Item {
                Layout.fillWidth: true
            }
            StyledText {
                visible: FocusMode.minutesToday > 0
                text: Translation.tr("%1 min today").arg(FocusMode.minutesToday)
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colSubtext
            }
        }
    }
}
