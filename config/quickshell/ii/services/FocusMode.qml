pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common
import QtQuick
import Quickshell

/**
 * One task at a time: ties the focus timer to a task and keeps notifications quiet meanwhile.
 */
Singleton {
    id: root
    readonly property var saved: Persistent.states.timer.pomodoro
    readonly property bool running: TimerService.pomodoroRunning
    readonly property bool onBreak: TimerService.pomodoroBreak
    readonly property bool focusing: running && !onBreak
    readonly property real left: Math.max(0, Math.min(1, TimerService.pomodoroSecondsLeft / TimerService.pomodoroLapDuration))
    readonly property bool started: running || onBreak || left < 1
    readonly property bool paused: started && !running
    readonly property color accent: onBreak ? "#34C759" : Appearance.colors.colPrimary
    readonly property string timeLeft: `${String(Math.floor(TimerService.pomodoroSecondsLeft / 60)).padStart(2, "0")}:${String(TimerService.pomodoroSecondsLeft % 60).padStart(2, "0")}`

    readonly property var tasks: Todo.list.map((item, index) => ({ content: item.content, done: item.done, index: index })).filter(item => !item.done)
    readonly property var task: tasks.find(item => item.content === saved.task) ?? tasks[0] ?? null
    readonly property int minutesToday: saved.day === today() ? saved.minutes : 0

    signal roundFinished()

    function today(): string {
        return Qt.formatDate(new Date(), "yyyy-MM-dd");
    }
    function choose(task) {
        saved.task = task.content;
    }
    function finish(task) {
        if (task) Todo.markDone(task.index);
    }

    onOnBreakChanged: {
        if (!running) return;
        if (onBreak) {
            saved.minutes = minutesToday + Math.round(TimerService.focusTime / 60);
            saved.day = today();
        }
        roundFinished();
    }
    onFocusingChanged: {
        if (focusing && !Notifications.silent) {
            Notifications.silent = true;
            saved.silenced = true;
        } else if (!focusing && saved.silenced) { // Only undo what was done here
            Notifications.silent = false;
            saved.silenced = false;
        }
    }
}
