import QtQuick
import QtQuick.Shapes

// A pointed star in NotchIris's 50×50 box
Shape {
    id: root
    property int points: 4
    property real outer: 18
    property real inner: 3
    property real turn: 0
    property color fill: "white"
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        fillColor: root.fill
        strokeColor: "transparent"
        PathSvg {
            path: {
                let d = "";
                for (let i = 0; i < root.points * 2; i++) {
                    const r = i % 2 ? root.inner : root.outer, a = root.turn + i * Math.PI / root.points;
                    d += `${i ? "L" : "M"} ${(25 + r * Math.sin(a)).toFixed(2)} ${(25 - r * Math.cos(a)).toFixed(2)} `;
                }
                return d + "Z";
            }
        }
    }
}
