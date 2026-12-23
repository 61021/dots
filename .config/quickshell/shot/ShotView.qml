import QtQuick
import Quickshell
import qs
import qs.components

// The screenshot surface over a still of the screen. Picking: the window under the pointer lights up,
// a click takes it (the empty desktop takes the whole screen), a drag draws a region. Editing: move or
// resize it and draw on it. Quick mode saves the moment something is picked.
Item {
    id: root

    property string picture: ""
    property var windows: []   // topmost first, in this screen's coordinates
    property bool quick: false
    readonly property bool ready: frame.status === Image.Ready
    readonly property bool failed: frame.status === Image.Error

    property string phase: "idle"   // idle | pick | edit | saving
    property var pointer: ({ x: 0, y: 0 })
    property rect sel: Qt.rect(0, 0, 0, 0)
    property var grip: null         // the drag under way: { how, x, y, sel }
    property var marks: []
    property var undone: []
    property var draft: null
    property string tool: "move"
    property int ink: 0
    property int size: 1
    readonly property var colors: [Theme.error, Theme.warning, Theme.success, Theme.info, "#fafafa", "#000000"]
    readonly property var tools: [
        { id: "move", name: "Move and resize", key: "V" },
        { id: "arrow", name: "Arrow", key: "A" },
        { id: "box", name: "Box", key: "R" },
        { id: "pen", name: "Pen", key: "P" },
        { id: "marker", name: "Highlighter", key: "H" },
        { id: "text", name: "Text", key: "T" },
        { id: "step", name: "Numbered steps", key: "N" },
        { id: "hide", name: "Hide", key: "B" }
    ]

    // Image pixels per screen unit: edges land on whole pixels.
    readonly property real px: ready && width > 0 ? frame.sourceSize.width / width : 1
    readonly property rect full: Qt.rect(0, 0, width, height)
    readonly property var hit: windows.find(w => pointer.x >= w.x && pointer.y >= w.y && pointer.x < w.x + w.w && pointer.y < w.y + w.h) ?? null
    readonly property bool drawing: phase === "pick" && grip !== null && grip.how === "new"
    readonly property rect shown: phase === "pick" && !drawing ? (hit ? Qt.rect(hit.x, hit.y, hit.w, hit.h) : full) : sel

    // `source` is a file of the picked pixels, or the still itself with `crop` as WxH+X+Y.
    signal saved(source: string, crop: string)
    signal cancelled
    signal finished

    function snap(v: real): real { return Math.round(v * px) / px; }
    function clamp(v: real, lo: real, hi: real): real { return Math.max(lo, Math.min(hi, v)); }
    function between(x1: real, y1: real, x2: real, y2: real): rect {
        const l = snap(clamp(Math.min(x1, x2), 0, width)), t = snap(clamp(Math.min(y1, y2), 0, height));
        return Qt.rect(l, t, snap(clamp(Math.max(x1, x2), 0, width)) - l, snap(clamp(Math.max(y1, y2), 0, height)) - t);
    }
    function start(at: var): void {
        typing.close();
        marks = [];
        undone = [];
        draft = null;
        grip = null;
        tool = "move";
        pointer = at;
        phase = "pick";
        forceActiveFocus();
    }
    function reset(): void {
        phase = "idle";
        marks = [];
        undone = [];
        draft = null;
        grip = null;
    }
    function take(area: rect): void {
        sel = area;
        phase = "edit";
        if (quick) save();
    }
    function pick(id: string): void {
        typing.commit();
        tool = id;
    }
    function resize(delta: real): void {
        if (delta !== 0) size = clamp(size + (delta > 0 ? 1 : -1), 0, 2);
    }
    function add(mark: var): void {
        marks = marks.concat([mark]);
        undone = [];
    }
    function undo(): void {
        if (!marks.length) return;
        undone = undone.concat([marks[marks.length - 1]]);
        marks = marks.slice(0, -1);
    }
    function redo(): void {
        if (!undone.length) return;
        marks = marks.concat([undone[undone.length - 1]]);
        undone = undone.slice(0, -1);
    }
    function save(): void {
        if (phase !== "edit" || sel.width < 1 || sel.height < 1) return;
        typing.commit();
        phase = "saving";
        const w = Math.round(sel.width * px), h = Math.round(sel.height * px);
        flash.restart();
        if (!marks.length) {
            saved(picture, `${w}x${h}+${Math.round(sel.x * px)}+${Math.round(sel.y * px)}`);
            return;
        }
        const target = picture.replace(".ppm", "-marked.ppm");
        const ok = out.grabToImage(result => saved(result.saveToFile(target) ? target : "", ""), Qt.size(w / Screen.devicePixelRatio, h / Screen.devicePixelRatio));
        if (!ok) saved("", "");
    }

    // Which part of the selection is under the pointer: an edge or corner, "in", or "new" outside it.
    function part(x: real, y: real): string {
        const r = 8, s = sel;
        if (x < s.x - r || y < s.y - r || x > s.x + s.width + r || y > s.y + s.height + r) return "new";
        const v = Math.abs(y - s.y) <= r ? "n" : Math.abs(y - s.y - s.height) <= r ? "s" : "";
        const h = Math.abs(x - s.x) <= r ? "w" : Math.abs(x - s.x - s.width) <= r ? "e" : "";
        return v + h || "in";
    }
    function down(x: real, y: real): void {
        pointer = { x, y };
        if (phase === "pick") {
            grip = { how: "wait", x, y };
        } else if (phase === "edit" && tool === "move") {
            // a copy: `sel` itself would keep following the property
            grip = { how: part(x, y), x, y, sel: Qt.rect(sel.x, sel.y, sel.width, sel.height) };
        } else if (phase === "edit" && tool === "text") {
            const open = typing.visible;
            typing.commit();
            if (!open) typing.open(x, y);
        } else if (phase === "edit" && tool === "step") {
            add({ kind: "step", color: colors[ink], size, pts: [{ x, y }], n: marks.filter(m => m.kind === "step").length + 1 });
        } else if (phase === "edit") {
            draft = { kind: tool, color: colors[ink], size, pts: [{ x, y }] };
        }
    }
    function drag(x: real, y: real, straight: bool): void {
        pointer = { x, y };
        if (draft) {
            const from = draft.pts[0];
            let to = { x, y };
            if (straight && draft.kind === "box" || straight && draft.kind === "hide") {
                const d = Math.max(Math.abs(x - from.x), Math.abs(y - from.y));
                to = { x: from.x + (x < from.x ? -d : d), y: from.y + (y < from.y ? -d : d) };
            } else if (straight) {
                const len = Math.hypot(x - from.x, y - from.y), turn = Math.round(Math.atan2(y - from.y, x - from.x) / (Math.PI / 4)) * Math.PI / 4;
                to = { x: from.x + len * Math.cos(turn), y: from.y + len * Math.sin(turn) };
            }
            const free = (draft.kind === "pen" || draft.kind === "marker") && !straight;
            draft = Object.assign({}, draft, { pts: free ? draft.pts.concat([to]) : [from, to] });
            return;
        }
        if (!grip) return;
        const g = grip;
        if (g.how === "wait") {
            if (Math.hypot(x - g.x, y - g.y) < 5) return;
            sel = between(g.x, g.y, x, y);
            grip = { how: "new", x: g.x, y: g.y };
        } else if (g.how === "new") {
            if (phase === "pick" || Math.hypot(x - g.x, y - g.y) >= 5) sel = between(g.x, g.y, x, y);
        } else if (g.how === "in") {
            sel = Qt.rect(snap(clamp(g.sel.x + x - g.x, 0, width - g.sel.width)), snap(clamp(g.sel.y + y - g.y, 0, height - g.sel.height)), g.sel.width, g.sel.height);
        } else {
            const l = g.sel.x, t = g.sel.y, r = l + g.sel.width, b = t + g.sel.height;
            const next = between(g.how.includes("w") ? x : l, g.how.includes("n") ? y : t, g.how.includes("e") ? x : r, g.how.includes("s") ? y : b);
            if (next.width >= 1 && next.height >= 1) sel = next;
        }
    }
    function up(): void {
        if (draft) {
            const p = draft.pts, last = p[p.length - 1];
            const far = Math.hypot(last.x - p[0].x, last.y - p[0].y) >= 3;
            if (far || draft.kind === "pen" && p.length > 1) add(draft);
            draft = null;
            return;
        }
        const g = grip;
        if (phase === "pick" && g) {
            const area = g.how === "wait" || sel.width < 1 || sel.height < 1 ? shown : sel;
            take(Qt.rect(area.x, area.y, area.width, area.height));
        }
        grip = null;
    }
    function nudge(dx: int, dy: int, grow: bool): void {
        const s = sel, d = 1 / px;
        if (grow) sel = Qt.rect(s.x, s.y, clamp(s.width + dx * d, d, width - s.x), clamp(s.height + dy * d, d, height - s.y));
        else sel = Qt.rect(clamp(s.x + dx * d, 0, width - s.width), clamp(s.y + dy * d, 0, height - s.height), s.width, s.height);
    }

    focus: true
    Keys.onPressed: event => {
        const ctrl = event.modifiers & Qt.ControlModifier, shift = event.modifiers & Qt.ShiftModifier;
        const step = { [Qt.Key_Left]: [-1, 0], [Qt.Key_Right]: [1, 0], [Qt.Key_Up]: [0, -1], [Qt.Key_Down]: [0, 1] }[event.key];
        event.accepted = true;
        if (event.key === Qt.Key_Escape) cancelled();
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || ctrl && (event.key === Qt.Key_C || event.key === Qt.Key_S)) {
            if (phase === "pick" && !grip) take(Qt.rect(shown.x, shown.y, shown.width, shown.height));
            else save();
        } else if (ctrl && event.key === Qt.Key_A) {
            if (phase === "pick") take(full);
            else if (phase === "edit") sel = full;
        } else if (phase !== "edit") return;
        else if (ctrl && event.key === Qt.Key_Z) shift ? redo() : undo();
        else if (step) nudge(step[0] * (ctrl ? 10 : 1), step[1] * (ctrl ? 10 : 1), shift);
        else if (event.key >= Qt.Key_1 && event.key < Qt.Key_1 + colors.length) ink = event.key - Qt.Key_1;
        else {
            const found = tools.find(t => event.key === t.key.charCodeAt(0));
            if (found && !ctrl) pick(found.id);
        }
    }

    // What a marked shot is read from; the still on top hides it.
    ShaderEffectSource {
        id: out
        x: root.sel.x
        y: root.sel.y
        width: root.sel.width
        height: root.sel.height
        sourceItem: sheet
        sourceRect: root.sel
        textureSize: Qt.size(Math.max(1, Math.round(width * root.px)), Math.max(1, Math.round(height * root.px)))
        smooth: false
        visible: root.marks.length > 0
    }

    Item {
        id: sheet
        anchors.fill: parent
        Image {
            id: frame
            anchors.fill: parent
            source: root.picture === "" ? "" : "file://" + root.picture
            cache: false
            asynchronous: true
            smooth: false
        }
        Item {
            x: root.sel.x
            y: root.sel.y
            width: root.sel.width
            height: root.sel.height
            clip: true
            Item {
                x: -root.sel.x
                y: -root.sel.y
                Repeater {
                    model: ScriptModel { values: root.marks }
                    Mark {
                        required property var modelData
                        required property int index
                        mark: modelData
                        still: frame
                        fresh: index === root.marks.length - 1
                    }
                }
                Loader {
                    active: root.draft !== null
                    sourceComponent: Mark {
                        mark: root.draft ?? { kind: "", color: "#000000", size: 0, pts: [{ x: 0, y: 0 }] }
                        still: frame
                    }
                }
            }
        }
    }

    // The lit area glides from window to window, and follows a drag exactly.
    Item {
        id: hole
        readonly property bool glide: root.phase === "pick" && !root.drawing && root.visible
        x: root.shown.x
        y: root.shown.y
        width: root.shown.width
        height: root.shown.height
        component Glide: NumberAnimation { duration: 160; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.out }
        Behavior on x { enabled: hole.glide; Glide {} }
        Behavior on y { enabled: hole.glide; Glide {} }
        Behavior on width { enabled: hole.glide; Glide {} }
        Behavior on height { enabled: hole.glide; Glide {} }
    }
    Item {
        id: shade
        anchors.fill: parent
        opacity: root.phase === "pick" || root.phase === "edit" ? 1 : 0
        Behavior on opacity {
            NumberAnimation { duration: Theme.menuIn; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.out }
        }
        component Dark: Rectangle { color: Qt.rgba(0, 0, 0, 0.5) }
        Dark { width: parent.width; height: hole.y }
        Dark { y: hole.y + hole.height; width: parent.width; height: parent.height - y }
        Dark { y: hole.y; width: hole.x; height: hole.height }
        Dark { x: hole.x + hole.width; y: hole.y; width: parent.width - x; height: hole.height }

        Rectangle {
            x: hole.x - 1
            y: hole.y - 1
            width: hole.width + 2
            height: hole.height + 2
            color: "transparent"
            border.width: 1
            border.color: Theme.fgHi
        }
        Repeater {
            model: root.phase === "edit" && root.tool === "move" ? [[0, 0], [0.5, 0], [1, 0], [0, 0.5], [1, 0.5], [0, 1], [0.5, 1], [1, 1]] : []
            Rectangle {
                required property var modelData
                x: hole.x + hole.width * modelData[0] - 4
                y: hole.y + hole.height * modelData[1] - 4
                width: 8
                height: 8
                radius: 4
                color: Theme.fgHi
                border.width: 1
                border.color: Qt.rgba(0, 0, 0, 0.4)
            }
        }
        // The size in real pixels, above the corner, or inside it at the top of the screen.
        Rectangle {
            x: root.clamp(hole.x, 8, root.width - width - 8)
            y: hole.y >= 34 ? hole.y - 30 : hole.y + 8
            width: dims.implicitWidth + 14
            height: 22
            radius: 7
            color: Theme.bg0
            visible: root.drawing || root.phase === "edit"
            T {
                id: dims
                anchors.centerIn: parent
                tnum: true
                font.pixelSize: 12
                text: Math.round(hole.width * root.px) + " × " + Math.round(hole.height * root.px)
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: {
            if (root.phase !== "edit") return Qt.CrossCursor;
            if (root.tool === "text") return Qt.IBeamCursor;
            if (root.tool !== "move") return Qt.CrossCursor;
            const how = root.grip ? root.grip.how : root.part(root.pointer.x, root.pointer.y);
            return ({ n: Qt.SizeVerCursor, s: Qt.SizeVerCursor, w: Qt.SizeHorCursor, e: Qt.SizeHorCursor, nw: Qt.SizeFDiagCursor, se: Qt.SizeFDiagCursor,
                      ne: Qt.SizeBDiagCursor, sw: Qt.SizeBDiagCursor, "in": Qt.SizeAllCursor })[how] ?? Qt.CrossCursor;
        }
        onPressed: mouse => {
            if (mouse.button === Qt.RightButton) root.cancelled();
            else root.down(mouse.x, mouse.y);
        }
        onPositionChanged: mouse => {
            if (pressed) root.drag(mouse.x, mouse.y, !!(mouse.modifiers & Qt.ShiftModifier));
            else root.pointer = { x: mouse.x, y: mouse.y };
        }
        onReleased: mouse => { if (mouse.button === Qt.LeftButton) root.up(); }
        onDoubleClicked: if (root.phase === "edit" && root.tool === "move") root.save()
        onWheel: wheel => root.resize(wheel.angleDelta.y)
    }

    TextEdit {
        id: typing
        function open(px: real, py: real): void {
            text = "";
            x = px;
            y = py - font.pixelSize * 0.7;
            visible = true;
            forceActiveFocus();
        }
        function close(): void {
            visible = false;
            text = "";
            root.forceActiveFocus();
        }
        function commit(): void {
            if (!visible) return;
            if (text.trim() !== "") root.add({ kind: "text", color: root.colors[root.ink], size: root.size, pts: [{ x, y }], text });
            close();
        }
        visible: false
        color: root.colors[root.ink]
        font.family: Theme.font
        font.styleName: "SemiBold"
        font.pixelSize: [18, 26, 38][root.size]
        renderType: Text.QtRendering
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape || (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !(event.modifiers & Qt.ShiftModifier)) {
                commit();
                event.accepted = true;
            }
        }
        Rectangle {
            z: -1
            anchors.fill: parent
            anchors.margins: -6
            radius: 6
            color: "transparent"
            border.width: 1
            border.color: Theme.borderHard
        }
    }

    ShotBar {
        id: bar
        readonly property bool want: root.phase === "edit" && !root.grip && !root.draft && !root.quick
        readonly property real under: root.sel.y + root.sel.height + 12
        // Above, it clears the size label, or sits beside it when the area is wide (a maximised window under the bar).
        readonly property real over: root.sel.y - height - (root.sel.width > width + 240 ? 7 : 40)
        view: root
        x: root.clamp(root.sel.x + (root.sel.width - width) / 2, 12, root.width - width - 12)
        y: (under + height + 12 <= root.height ? under : over >= 4 ? over : root.sel.y + root.sel.height - height - 16) + lift
        property real lift: want ? 0 : -8
        opacity: want ? 1 : 0
        visible: opacity > 0
        Behavior on lift {
            NumberAnimation { duration: bar.want ? Theme.menuIn : 0; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.out }
        }
        Behavior on opacity {
            NumberAnimation { duration: bar.want ? Theme.menuIn : 0; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.out }
        }
    }

    // The shutter: the picked area blinks white while the shade lifts.
    Rectangle {
        x: root.sel.x
        y: root.sel.y
        width: root.sel.width
        height: root.sel.height
        color: "#ffffff"
        opacity: 0
        NumberAnimation on opacity {
            id: flash
            running: false
            from: 0.45
            to: 0
            duration: 200
            easing.type: Easing.OutQuad
            onFinished: root.finished()
        }
    }
}
