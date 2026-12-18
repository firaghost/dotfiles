import QtQuick
import QtQuick.Shapes

// One anime-style iris, drawn in a 50×50 box as GPU vector shapes (sharp at any size, free to rotate).
// Patterns after the eyes in Naruto: tomoe, kaleidoscope, ripples, the toad's bar pupil, the pale eye.
Item {
    id: iris
    property string kind: "sharingan"
    implicitWidth: 50
    implicitHeight: 50
    width: 50
    height: 50

    // [centre, rim, ink]
    readonly property var palettes: ({
        sharingan: ["#FF4458", "#A1001A", "#140005"],
        mangekyo: ["#FF3548", "#8C0015", "#0E0003"],
        rinneSharingan: ["#E8405A", "#6E0A28", "#16030B"],
        rinnegan: ["#F1EBFF", "#9C88D6", "#2E2152"],
        sage: ["#FFD978", "#E27A10", "#211000"],
        byakugan: ["#FFFFFF", "#D3CDE6", "#8F88AB"],
        spiral: ["#FFFFFF", "#E4DEF2", "#2A2142"], // Dizzy @_@
        // After other anime eyes: a star in a galaxy (Oshi no Ko), a starry iris, a cat's slit,
        // a cut gem, the glowing blue of Gojo's, Makima's golden rings
        star: ["#FF8BD8", "#6B2BD9", "#FFFFFF"],
        galaxy: ["#6FB6FF", "#0C1F70", "#05061A"],
        cat: ["#E6FA6A", "#4FA01A", "#0C1400"],
        crystal: ["#9FF0FF", "#2B44C9", "#FFFFFF"],
        sixEyes: ["#D2FAFF", "#1D8CE6", "#04203A"],
        ringed: ["#FFD966", "#D9651A", "#5A1E00"],
        normal: ["#8FD49A", "#2E8A58", "#050A07"] // Green, the rarest eye colour (about 2% of people)
    })
    readonly property var colors: palettes[kind] ?? palettes.sharingan
    readonly property color glow: colors[1]
    readonly property bool tomoeKind: kind === "sharingan" || kind === "rinneSharingan" || kind === "mangekyo"

    // Fixed scatter of points (golden angle): galaxy specks
    function scatter(n: int, inner: real, outer: real): var {
        return Array.from({ length: n }, (_, i) => {
            const a = i * 2.39996, f = (i + 0.5) / n, r = inner + (outer - inner) * Math.sqrt(f);
            return { x: 25 + r * Math.cos(a), y: 25 + r * Math.sin(a), big: i % 5 === 0, tint: ["#FFFFFF", "#FFE7A3", "#A8E6FF", "#FFB3E6"][i % 4] };
        });
    }
    function star(points: int, outer: real, inner: real, turn: real): string {
        let d = "";
        for (let i = 0; i < points * 2; i++) {
            const r = i % 2 ? inner : outer, a = turn + i * Math.PI / points;
            d += `${i ? "L" : "M"} ${(25 + r * Math.sin(a)).toFixed(2)} ${(25 - r * Math.cos(a)).toFixed(2)} `;
        }
        return d + "Z";
    }
    component Specks: Repeater {
        id: specks
        property int count: 24
        property real inner: 6
        property real outer: 21
        model: iris.scatter(count, inner, outer)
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
    component Star: Shape {
        id: starShape
        property int points: 4
        property real outer: 18
        property real inner: 3
        property real turn: 0
        property color fill: "white"
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: starShape.fill
            strokeColor: "transparent"
            PathSvg { path: iris.star(starShape.points, starShape.outer, starShape.inner, starShape.turn) }
        }
    }

    component Disc: Shape {
        id: disc
        property real r: 10
        property color fill: "transparent"
        property color line: "transparent"
        property real lineWidth: 0
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: disc.fill
            strokeColor: disc.line
            strokeWidth: disc.lineWidth
            PathAngleArc { centerX: 25; centerY: 25; radiusX: disc.r; radiusY: disc.r; startAngle: 0; sweepAngle: 360 }
        }
    }
    // A comma-shaped tomoe sitting on a ring of radius `ring`, its tail running clockwise
    component Tomoe: Shape {
        id: tomoe
        property real ring: 15
        property real k: 1
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        readonly property real cy: 25 - ring
        ShapePath {
            fillColor: iris.colors[2]
            strokeColor: "transparent"
            PathSvg {
                path: {
                    const k = tomoe.k, x = 25, y = tomoe.cy, r = 3.6 * k;
                    const p = (dx, dy) => `${x + dx * k} ${y + dy * k}`;
                    return `M ${p(3.6, 0)} A ${r} ${r} 0 1 1 ${p(-3.6, 0)} C ${p(-3.6, -4.6)} ${p(2, -6.4)} ${p(7.6, -5.2)} C ${p(3.8, -4.4)} ${p(3.6, -2.2)} ${p(3.6, 0)} Z`;
                }
            }
        }
    }

    // The iris itself: a soft radial gradient with a dark rim
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: iris.colors[2]
            strokeWidth: 1.6
            fillGradient: RadialGradient {
                centerX: 25; centerY: 25; centerRadius: 24
                focalX: 25; focalY: 22; focalRadius: 0
                GradientStop { position: 0; color: iris.colors[0] }
                GradientStop { position: 0.75; color: iris.colors[1] }
                GradientStop { position: 1; color: Qt.darker(iris.colors[1], 1.5) }
            }
            PathAngleArc { centerX: 25; centerY: 25; radiusX: 23.5; radiusY: 23.5; startAngle: 0; sweepAngle: 360 }
        }
    }

    Item { // Sharingan: a ring, three tomoe and the pupil
        anchors.fill: parent
        visible: iris.kind === "sharingan"
        Disc { r: 14.5; line: iris.colors[2]; lineWidth: 1.2 }
        Repeater {
            model: 3
            Tomoe { required property int index; rotation: index * 120; ring: 14.5 }
        }
        Disc { r: 5; fill: iris.colors[2] }
    }

    Item { // Mangekyō: three curved blades sweeping out of the pupil (a pinwheel)
        anchors.fill: parent
        visible: iris.kind === "mangekyo"
        Repeater {
            model: 3
            Shape {
                required property int index
                anchors.fill: parent
                rotation: index * 120
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: iris.colors[2]
                    strokeColor: "transparent"
                    PathSvg { path: "M 25 19 C 30 13 36 8 43 11 C 38 13 34 17 32 22 C 30 26 28 27 25 27 Z" }
                }
            }
        }
        Disc { r: 7.5; fill: iris.colors[2] }
        Disc { r: 3; fill: iris.colors[1] }
    }

    Item { // Rinne-Sharingan: red ripples with tomoe on two of them
        anchors.fill: parent
        visible: iris.kind === "rinneSharingan"
        Repeater {
            model: [8, 13.5, 19]
            Disc { required property real modelData; r: modelData; line: iris.colors[2]; lineWidth: 1.1 }
        }
        Repeater {
            model: 3
            Tomoe { required property int index; rotation: index * 120; ring: 13.5; k: 0.7 }
        }
        Repeater {
            model: 3
            Tomoe { required property int index; rotation: 60 + index * 120; ring: 19; k: 0.7 }
        }
        Disc { r: 3.2; fill: iris.colors[2] }
    }

    Item { // Rinnegan: concentric ripples
        anchors.fill: parent
        visible: iris.kind === "rinnegan"
        Repeater {
            model: [5.5, 10.5, 15.5, 20.5]
            Disc { required property real modelData; r: modelData; line: iris.colors[2]; lineWidth: 1.4 }
        }
        Disc { r: 2.4; fill: iris.colors[2] }
    }

    Item { // Sage: the toad's gold eye with a bar pupil
        anchors.fill: parent
        visible: iris.kind === "sage"
        Disc { r: 19; line: Qt.alpha(iris.colors[2], 0.35); lineWidth: 1 }
        Rectangle {
            anchors.centerIn: parent
            width: 27
            height: 6.5
            radius: 3.25
            color: iris.colors[2]
            antialiasing: true
        }
    }

    Shape { // Dizzy: a spiral, @_@
        anchors.fill: parent
        visible: iris.kind === "spiral"
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: "transparent"
            strokeColor: iris.colors[2]
            strokeWidth: 2.4
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg {
                path: {
                    let d = "M 25 25";
                    for (let a = 0.3; a <= 19; a += 0.3) {
                        const r = 1 + a * 1.08;
                        d += ` L ${(25 + r * Math.cos(a)).toFixed(2)} ${(25 + r * Math.sin(a)).toFixed(2)}`;
                    }
                    return d;
                }
            }
        }
    }

    Item { // Star: a galaxy with a big white six-pointed star, twinkling (Oshi no Ko)
        anchors.fill: parent
        visible: iris.kind === "star"
        Specks { count: 30; inner: 4; outer: 21 }
        Disc { r: 12; fill: "#55FFB8F0" }
        Item {
            anchors.fill: parent
            SequentialAnimation on scale {
                running: iris.kind === "star" && iris.visible
                loops: Animation.Infinite
                NumberAnimation { to: 1.12; duration: 900; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.9; duration: 900; easing.type: Easing.InOutSine }
            }
            Star { points: 6; outer: 19; inner: 3.4; fill: "#FFE9FB" }
            Star { points: 4; outer: 9; inner: 1.6; turn: 0.4; fill: "white" }
        }
    }

    Item { // Galaxy: deep blue full of stars, a dark pupil
        anchors.fill: parent
        visible: iris.kind === "galaxy"
        Disc { r: 15; fill: "#2A2FD0FF" }
        Specks { count: 36; inner: 6; outer: 21.5 }
        Disc { r: 6; fill: iris.colors[2] }
        Disc { r: 22.3; line: "#CC030A30"; lineWidth: 2.2 }
    }

    Item { // Cat: a vertical slit
        anchors.fill: parent
        visible: iris.kind === "cat"
        Disc { r: 13; fill: "#40FFF8B0" }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: iris.colors[2]
                strokeColor: "transparent"
                PathSvg { path: "M 25 6 C 29 15 29 35 25 44 C 21 35 21 15 25 6 Z" }
            }
        }
        Disc { r: 22.3; line: "#B3203A00"; lineWidth: 2 }
    }

    Item { // Crystal: a cut gem, facets in blues and violets, a star at its heart
        anchors.fill: parent
        visible: iris.kind === "crystal"
        Repeater {
            model: 12
            Shape {
                required property int index
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: ["#7FE3FF", "#3B5BE0", "#B48CFF", "#2CC5F0", "#5B3FD9", "#9FF0FF"][index % 6]
                    strokeColor: "#66FFFFFF"
                    strokeWidth: 0.5
                    PathSvg {
                        path: {
                            const a0 = index * Math.PI / 6, a1 = a0 + Math.PI / 6, r = 23, m = 9;
                            const p = (a, rr) => `${(25 + rr * Math.cos(a)).toFixed(2)} ${(25 + rr * Math.sin(a)).toFixed(2)}`;
                            return `M ${p(a0 + 0.26, m)} L ${p(a0, r)} L ${p(a1, r)} Z`;
                        }
                    }
                }
            }
        }
        Disc { r: 9.5; fill: "#CC6E8CFF" }
        Star { points: 4; outer: 11; inner: 2; fill: "white" }
    }

    Item { // Six Eyes: glowing sky blue, bright fibres, a small dark pupil (Gojo's)
        anchors.fill: parent
        visible: iris.kind === "sixEyes"
        Repeater {
            model: 36
            Item {
                required property int index
                anchors.fill: parent
                rotation: index * 10
                Rectangle {
                    x: 25 - width / 2
                    y: 3.5
                    width: 0.8
                    height: 15
                    radius: 0.4
                    color: index % 2 ? "#CCFFFFFF" : "#8099F0FF"
                    antialiasing: true
                }
            }
        }
        Disc { r: 7; fill: "#80FFFFFF" }
        Disc { r: 4; fill: iris.colors[2] }
        Disc { r: 22.5; line: "#E6083A70"; lineWidth: 2.4 }
    }

    Item { // Ringed: golden rings round a small pupil (Makima's)
        anchors.fill: parent
        visible: iris.kind === "ringed"
        Repeater {
            model: [6, 10, 14, 18, 21.5]
            Disc { required property real modelData; r: modelData; line: Qt.alpha(iris.colors[2], 0.75); lineWidth: 1.2 }
        }
        Disc { r: 2.6; fill: iris.colors[2] }
    }

    Item { // Normal: a green eye drawn like a real one: fibres, a gold burst round the pupil, a dark rim
        anchors.fill: parent
        visible: iris.kind === "normal"
        Repeater { // Iris fibres, radiating out
            model: 30
            Item {
                required property int index
                anchors.fill: parent
                rotation: index * 12 + (index % 2) * 4
                Rectangle { // From the pupil's edge (r 8) out to the rim (r 21)
                    x: 25 - width / 2
                    y: 4
                    width: parent.index % 3 === 0 ? 1.1 : 0.7
                    height: 13
                    radius: width / 2
                    color: parent.index % 2 ? "#5AC8E6A0" : "#40D9FFE0"
                    antialiasing: true
                }
            }
        }
        Disc { r: 11.5; fill: "#B8E0A43A" } // Central heterochromia: gold round the pupil
        Disc { r: 22.5; line: "#E6082A1A"; lineWidth: 2.6 } // Limbal ring
        Disc { r: 7.2; fill: iris.colors[2] }
    }

    Item { // Byakugan: pale, almost no pupil
        anchors.fill: parent
        visible: iris.kind === "byakugan"
        Disc { r: 13; line: Qt.alpha(iris.colors[2], 0.6); lineWidth: 1 }
        Disc { r: 19; line: Qt.alpha(iris.colors[2], 0.35); lineWidth: 0.8 }
        Disc { r: 3; fill: Qt.alpha(iris.colors[2], 0.5) }
    }
}
