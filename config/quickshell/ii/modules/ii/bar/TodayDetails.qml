pragma ComponentBehavior: Bound
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.sidebarRight.calendar
import qs.services
import QtQuick
import Quickshell

// Time, date, to-dos and calendar
Row {
    id: root
    readonly property var todos: Todo.list.filter(item => !item.done)
    spacing: 26
    Column {
        width: 190
        topPadding: 8
        spacing: 2
        StyledText {
            text: DateTime.time
            font.pixelSize: 40
            font.weight: Font.DemiBold
            color: Appearance.colors.colOnLayer1
        }
        StyledText {
            text: Qt.locale().toString(DateTime.clock.date, "dddd")
            font.pixelSize: Appearance.font.pixelSize.larger
            color: Appearance.colors.colPrimary
        }
        StyledText {
            text: Qt.locale().toString(DateTime.clock.date, "d MMMM yyyy")
            color: Appearance.colors.colOnLayer1
        }
        StyledText {
            bottomPadding: 12
            text: Translation.tr("On for %1").arg(DateTime.uptime)
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.colors.colSubtext
        }
        Repeater {
            model: ScriptModel {
                values: root.todos.slice(0, 4)
            }
            Row {
                id: todo
                required property var modelData
                spacing: 6
                MaterialSymbol {
                    text: "radio_button_unchecked"
                    iconSize: 16
                    color: Appearance.colors.colPrimary
                }
                StyledText {
                    width: 165
                    elide: Text.ElideRight
                    text: todo.modelData.content
                    color: Appearance.colors.colOnLayer1
                }
            }
        }
        StyledText {
            text: root.todos.length === 0 ? Translation.tr("Nothing to do") : root.todos.length > 4 ? Translation.tr("and %1 more").arg(root.todos.length - 4) : ""
            visible: text !== ""
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.colors.colSubtext
        }
    }
    CalendarWidget {}
}
