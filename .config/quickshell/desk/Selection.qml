import QtQuick
import Quickshell

// One drag: an elastic pane of light. Its corner is glued to the pointer, its moving
// sides trail on a spring, and letting go snaps it shut into the pointer.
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
    readonly property real snap: 0.13

    readonly property real life: 0.45 + Math.min(0.2, span / 5000)
    readonly property real t: Math.max(0, Math.min(1, (sinceDrop - snap * 0.7) / (life - snap * 0.7)))
    readonly property real ring: (1 - Math.pow(1 - t, 2.2)) * (span + reach)
    readonly property real ripple: held || t === 0 ? 0 : 1 - t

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
        const stiff = 800, drag = 22;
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
        readonly property real texel: 1 / Screen.devicePixelRatio
        readonly property size size: Qt.size(width, height)
        readonly property real shut: Math.min(1, root.sinceDrop / root.snap)
        // Slow to leave, fast to arrive, like a stretched band let go.
        readonly property real pull: shut * shut * shut
        readonly property point tip: root.tip
        readonly property point from: Qt.point(root.from.x + (tip.x - root.from.x) * pull, root.from.y + (tip.y - root.from.y) * pull)
        readonly property point bend: Qt.point(bow(root.soft.x - tip.x, tip.x - from.x), bow(root.soft.y - tip.y, tip.y - from.y))
        readonly property real frame: Math.min(1, root.age / 0.05) * (1 - pull * pull)
        readonly property real dim: Math.min(1, Math.hypot(tip.x - from.x, tip.y - from.y) / 260)
        readonly property real flash: root.held ? 0 : Math.max(0, shut < 1 ? pull : 1 - (root.sinceDrop - root.snap) / 0.16)

        function bow(lag: real, side: real): real {
            const most = Math.min(46, Math.abs(side) * 0.3);
            return most < 1 ? 0 : most * Math.tanh(lag / 40);
        }

        anchors.fill: parent
        visible: root.active
        fragmentShader: Quickshell.shellDir + "/shaders/pane.frag.qsb"
    }
}
