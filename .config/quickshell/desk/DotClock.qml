import QtQuick
import Quickshell
import qs

// The time, set in dots. A minute change sends each
// digit's dots to their new places; a drag brightens and parts them, its ripple throws them.
Item {
    id: root

    required property Repeater drags
    required property bool awake

    readonly property int gap: 26
    readonly property var columns: [0, 6, 14, 20]
    readonly property int slots: 17
    readonly property int col0: Math.round((width / gap - 25) / 2)
    readonly property int row0: Math.round(height * 0.3 / gap) - 3
    readonly property var glyphs: [
        "01110 10001 10001 10001 10001 10001 01110", "00100 01100 00100 00100 00100 00100 01110",
        "01110 10001 00001 00010 00100 01000 11111", "11111 00010 00100 00010 00001 10001 01110",
        "00010 00110 01010 10010 11111 00010 00010", "11111 10000 11110 00001 00001 10001 01110",
        "00110 01000 10000 11110 10001 10001 01110", "11111 00001 00010 00100 01000 01000 01000",
        "01110 10001 10001 01110 10001 10001 01110", "01110 10001 10001 01111 00001 00010 01100"
    ].map(rows => {
        const on = [];
        rows.split(" ").forEach((row, y) => row.split("").forEach((c, x) => {
            if (c === "1") on.push({ x: x, y: y });
        }));
        return on;
    })

    readonly property string time: {
        const d = clock.date;
        return String(d.getHours() % 12 || 12).padStart(2, "0") + String(d.getMinutes()).padStart(2, "0");
    }
    property string shown: ""
    property bool moving: false

    function wake(): void {
        moving = true;
    }
    function place(col: int, row: int): point {
        return Qt.point((col0 + col + 0.5) * gap, (row0 + row + 0.5) * gap);
    }

    // Each new dot takes the nearest free old one; old dots left over melt into the nearest new dot.
    function set(jump: bool): void {
        if (dots.count === 0 || width === 0) return;
        for (let d = 0; d < 4; d++) {
            if (!jump && shown[d] === time[d]) continue;
            const goal = glyphs[Number(time[d])].map(c => place(columns[d] + c.x, c.y));
            const all = [];
            for (let i = 0; i < slots; i++) all.push(dots.itemAt(d * slots + i) as Dot);
            const near = (list, p) => list.reduce((a, b) =>
                Math.hypot(b.home.x - p.x, b.home.y - p.y) < Math.hypot(a.home.x - p.x, a.home.y - p.y) ? b : a);
            const free = all.slice(), next = [];
            for (const lit of [true, false]) {
                for (const p of goal) {
                    if (next.some(n => n.p === p)) continue;
                    const pool = free.filter(o => o.lit === lit);
                    if (pool.length === 0) continue;
                    const pick = near(pool, p);
                    next.push({ dot: pick, p: p, lit: true });
                    free.splice(free.indexOf(pick), 1);
                }
            }
            for (const o of free) {
                const p = goal.reduce((a, b) => Math.hypot(b.x - o.home.x, b.y - o.home.y) < Math.hypot(a.x - o.home.x, a.y - o.home.y) ? b : a);
                next.push({ dot: o, p: p, lit: false });
            }
            for (const n of next) n.dot.send(n.p, n.lit, jump);
        }
        for (let i = 0; i < 2; i++) (dots.itemAt(4 * slots + i) as Dot).send(place(12, 2 + i * 2), true, jump);
        shown = time;
        wake();
    }

    onTimeChanged: set(false)
    onWidthChanged: set(true)
    onHeightChanged: set(true)
    Component.onCompleted: set(true)

    opacity: awake ? 0.95 : 0.6
    Behavior on opacity {
        NumberAnimation { duration: 400; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.out }
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    FrameAnimation {
        running: root.moving
        onTriggered: {
            const dt = Math.min(frameTime, 0.05);
            const n = Math.ceil(dt / 0.008);
            const live = [];
            for (let i = 0; i < root.drags.count; i++) {
                const s = root.drags.itemAt(i) as Selection;
                if (s.active) live.push(s);
            }
            let still = live.length === 0;
            for (let i = 0; i < dots.count; i++) {
                const dot = dots.itemAt(i) as Dot;
                for (let k = 0; k < n; k++) dot.step(dt / n, live);
                dot.draw();
                if (still && !dot.settled()) still = false;
            }
            if (still) root.moving = false;
        }
    }

    component Dot: Rectangle {
        id: dot

        property point home
        property bool lit: false
        property real px: 0
        property real py: 0
        property real vx: 0
        property real vy: 0
        property real glow: 0
        property real grow: 0
        // Uneven springs, so a digit pours over instead of sliding as a block.
        required property int index
        readonly property real stiff: 60 + (index * 37 % 17) * 5

        function send(p: point, on: bool, jump: bool): void {
            home = p;
            lit = on;
            if (!jump) return;
            px = p.x;
            py = p.y;
            vx = vy = 0;
            grow = on ? 1 : 0;
            draw();
        }
        function step(dt: real, live: var): void {
            let ax = (home.x - px) * stiff - vx * 11;
            let ay = (home.y - py) * stiff - vy * 11;
            for (const s of live) {
                const dx = px - s.tip.x, dy = py - s.tip.y;
                const far = Math.max(1, Math.hypot(dx, dy));
                let push = 0;
                if (s.held) push = 5200 * Math.exp(-far * far / 5000);
                else push = 9000 * s.ripple * Math.exp(-(far - s.ring) * (far - s.ring) / 1400);
                ax += dx / far * push;
                ay += dy / far * push;
            }
            vx += ax * dt;
            vy += ay * dt;
            px += vx * dt;
            py += vy * dt;
            const inside = live.some(s => s.held && px > Math.min(s.from.x, s.soft.x) && px < Math.max(s.from.x, s.soft.x)
                                       && py > Math.min(s.from.y, s.soft.y) && py < Math.max(s.from.y, s.soft.y));
            glow += ((inside ? 1 : 0) - glow) * Math.min(1, dt * 14);
            // A dot on its way out shrinks only once it is nearly there.
            const close = Math.hypot(home.x - px, home.y - py) < 10;
            grow += ((lit ? 1 : close ? 0 : grow) - grow) * Math.min(1, dt * 10);
        }
        function draw(): void {
            const r = (3.6 + glow * 1.6) * grow;
            width = r * 2;
            x = px - r;
            y = py - r;
        }
        function settled(): bool {
            return Math.abs(vx) + Math.abs(vy) < 0.5 && Math.hypot(home.x - px, home.y - py) < 0.05
                && glow < 0.01 && Math.abs(grow - (lit ? 1 : 0)) < 0.01;
        }

        height: width
        radius: width / 2
        color: Theme.fgHi
        visible: grow > 0.02
    }

    Repeater {
        id: dots
        model: 4 * root.slots + 2
        Dot {}
        onCountChanged: root.set(true)
    }
}
