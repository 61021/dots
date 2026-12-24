import QtQuick
import Quickshell

// One drag: a box glued to the pointer over a field of dots. The dots answer a
// softer box on a spring, and letting go sends a ripple out from the pointer.
Item {
    id: root

    readonly property real reach: 200
    property bool active: false
    property bool held: false
    property point from
    property point tip
    property point soft
    property point speed
    property real age: 0
    property real sinceDrop: 0
    property real span: 0

    readonly property real life: 0.55 + Math.min(0.45, span / 3000)
    readonly property real t: Math.min(1, sinceDrop / life)

    function press(x: real, y: real): void {
        from = tip = soft = Qt.point(x, y);
        speed = Qt.point(0, 0);
        age = 0;
        sinceDrop = 0;
        held = true;
        active = true;
    }
    function move(x: real, y: real): void {
        tip = Qt.point(x, y);
    }
    function release(): void {
        span = Math.hypot(tip.x - from.x, tip.y - from.y);
        held = false;
    }
    function step(dt: real): void {
        const stiff = 260, drag = 19;
        const vx = speed.x + ((tip.x - soft.x) * stiff - speed.x * drag) * dt;
        const vy = speed.y + ((tip.y - soft.y) * stiff - speed.y * drag) * dt;
        speed = Qt.point(vx, vy);
        soft = Qt.point(soft.x + vx * dt, soft.y + vy * dt);
    }

    FrameAnimation {
        running: root.active
        onTriggered: {
            const dt = Math.min(frameTime, 0.05);
            const n = Math.ceil(dt / 0.004);
            for (let i = 0; i < n; i++) root.step(dt / n);
            root.age += dt;
            if (root.held) return;
            root.sinceDrop += dt;
            if (root.t >= 1) root.active = false;
        }
    }

    ShaderEffect {
        readonly property real x0: Math.floor(Math.min(root.from.x, root.tip.x, root.soft.x) - root.reach)
        readonly property real y0: Math.floor(Math.min(root.from.y, root.tip.y, root.soft.y) - root.reach)

        readonly property real texel: 1 / Screen.devicePixelRatio
        readonly property size size: Qt.size(width, height)
        readonly property point origin: Qt.point(x, y)
        readonly property point tip: root.tip
        readonly property vector4d box: Qt.vector4d(root.from.x, root.from.y, root.tip.x, root.tip.y)
        readonly property vector4d soft: Qt.vector4d(root.from.x, root.from.y, root.soft.x, root.soft.y)
        readonly property real show: Math.min(1, root.age / 0.12)
        readonly property real frame: Math.max(0, 1 - root.sinceDrop / 0.16)
        readonly property real ring: (1 - Math.pow(1 - root.t, 2.2)) * (root.span + root.reach)
        readonly property real ripple: root.held ? 0 : 1 - root.t

        visible: root.active
        x: x0
        y: y0
        width: Math.ceil(Math.max(root.from.x, root.tip.x, root.soft.x) + root.reach) - x0
        height: Math.ceil(Math.max(root.from.y, root.tip.y, root.soft.y) + root.reach) - y0
        fragmentShader: Quickshell.shellDir + "/shaders/desk.frag.qsb"
    }
}
