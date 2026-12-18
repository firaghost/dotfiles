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
    onTargetChanged: {
        // Steps at once, in the same frame as whatever changed the target: waiting for the
        // next frame (whose first tick also has no elapsed time) shows as a dead frame, a stutter
        if (!frames.running) step(1 / 60);
        frames.running = value !== target;
    }

    function step(seconds: real) {
        const stiffness = Math.pow(2 * Math.PI / response, 2);
        const friction = 4 * Math.PI * dampingFraction / response;
        const dt = Math.min(seconds, 0.05); // A stalled frame must not fling it
        const steps = Math.ceil(dt / 0.004);
        const h = dt / steps;
        let x = value, v = velocity;
        for (let i = 0; i < steps; i++) {
            v += (-stiffness * (x - target) - friction * v) * h;
            x += v * h;
        }
        if (Math.abs(x - target) < 0.25 && Math.abs(v) < 3) {
            x = target;
            v = 0;
        }
        velocity = v;
        value = x;
    }

    property FrameAnimation frames: FrameAnimation {
        running: false
        onTriggered: {
            spring.step(frameTime > 0 ? frameTime : 1 / 60);
            if (spring.value === spring.target) running = false;
        }
    }
}
