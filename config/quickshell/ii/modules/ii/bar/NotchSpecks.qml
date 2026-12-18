import QtQuick

// Star specks scattered over NotchIris's 50×50 box, by the golden angle so they never clump
Repeater {
    id: root
    property int count: 24
    property real inner: 6
    property real outer: 21
    model: Array.from({ length: count }, (_, i) => {
        const a = i * 2.39996, r = inner + (outer - inner) * Math.sqrt((i + 0.5) / count);
        return { x: 25 + r * Math.cos(a), y: 25 + r * Math.sin(a), big: i % 5 === 0, tint: ["#FFFFFF", "#FFE7A3", "#A8E6FF", "#FFB3E6"][i % 4] };
    })
    Rectangle {
        required property var modelData
        x: modelData.x - width / 2
        y: modelData.y - height / 2
        width: modelData.big ? 1.8 : 1.1
        height: width
        radius: width / 2
        color: modelData.tint
        opacity: modelData.big ? 0.95 : 0.7
        antialiasing: true
    }
}
