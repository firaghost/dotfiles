import QtQuick

// A spring with SwiftUI's two dials, so values from Apple-style apps carry over as they are:
// response is how long one swing takes (seconds), dampingFraction 1 settles with no bounce, lower bounces.
// A new target mid-flight keeps the current speed, so interrupted motion never jumps.
QtObject {
    id: spring
    property real target: 0
    property real value: 0
    property real velocity: 0
    property real response: 0.42
    property real dampingFraction: 0.8
    readonly property bool moving: frames.running

    Component.onCompleted: value = target
    onTargetChanged: frames.running = true

    property FrameAnimation frames: FrameAnimation {
        running: false
        onTriggered: {
            const stiffness = Math.pow(2 * Math.PI / spring.response, 2);
            const friction = 4 * Math.PI * spring.dampingFraction / spring.response;
            const dt = Math.min(frameTime, 0.05); // A stalled frame must not fling it
            const steps = Math.ceil(dt / 0.004);
            const h = dt / steps;
            let x = spring.value, v = spring.velocity;
            for (let i = 0; i < steps; i++) {
                v += (-stiffness * (x - spring.target) - friction * v) * h;
                x += v * h;
            }
            if (Math.abs(x - spring.target) < 0.25 && Math.abs(v) < 3) {
                x = spring.target;
                v = 0;
                running = false;
            }
            spring.velocity = v;
            spring.value = x;
        }
    }
}
