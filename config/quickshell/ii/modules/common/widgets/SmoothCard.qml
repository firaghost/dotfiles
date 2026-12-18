import QtQuick
import QtQuick.Shapes
import qs.modules.common

// Card with continuous ("squircle") corners: the curve eases into the sides instead of starting abruptly
Item {
    id: root
    property color color: Appearance.colors.colLayer1
    property color borderColor: "transparent"
    property real radius: 36
    readonly property real reach: Math.min(radius * 1.3, width / 2, height / 2) // How far the corner extends along a side
    // 0.5523 draws a true circle, for when there is no room to ease in
    readonly property real tension: 0.5523 + 0.2 * Math.max(0, Math.min(1, (reach / radius - 1) / 0.3))
    readonly property real near: reach * (1 - tension)

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            id: path
            readonly property real l: 0.5
            readonly property real t: 0.5
            readonly property real r: root.width - 0.5
            readonly property real b: root.height - 0.5
            fillColor: root.color
            strokeColor: root.borderColor
            strokeWidth: 1
            startX: root.reach
            startY: t
            PathLine { x: path.r - root.reach; y: path.t }
            PathCubic { x: path.r; y: path.t + root.reach; control1X: path.r - root.near; control1Y: path.t; control2X: path.r; control2Y: path.t + root.near }
            PathLine { x: path.r; y: path.b - root.reach }
            PathCubic { x: path.r - root.reach; y: path.b; control1X: path.r; control1Y: path.b - root.near; control2X: path.r - root.near; control2Y: path.b }
            PathLine { x: path.l + root.reach; y: path.b }
            PathCubic { x: path.l; y: path.b - root.reach; control1X: path.l + root.near; control1Y: path.b; control2X: path.l; control2Y: path.b - root.near }
            PathLine { x: path.l; y: path.t + root.reach }
            PathCubic { x: path.l + root.reach; y: path.t; control1X: path.l; control1Y: path.t + root.near; control2X: path.l + root.near; control2Y: path.t }
        }
    }
}
