import QtQuick
import qs

// A menu joined to the button that opened it: the two share one outline, the button as its tab. It slides
// out from under the button, bottom edge first, then its shoulders spring out to the full width. The button
// never moves; while `joined` is above 0 it must not draw its own ground, this draws it.
// The shape is shaders/joined.frag; rebuild it (under a new name to see it live: Qt keeps the old one, by
// path, until the shell restarts) with
// /usr/lib/qt6/bin/qsb --glsl "300 es,330" -o shaders/joined.frag.qsb shaders/joined.frag
Item {
    id: root

    property bool open: false
    property Item from: null
    property color fromFill: Theme.bg1
    property color line: Theme.edge
    property real fromRadius: 14
    property real gap: 8
    default property alias content: holder.data

    readonly property real joined: Math.max(0, Math.min(1, progress))
    property real progress: open ? 1 : 0
    Behavior on progress {
        id: slide
        NumberAnimation { duration: slide.targetValue > 0 ? Theme.drawerIn : Ui.popup === "" ? 0 : Theme.drawerOut; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.out }
    }
    property real spread: open ? 1 : 0
    Behavior on spread {
        id: widen
        NumberAnimation { duration: widen.targetValue > 0 ? Theme.drawerIn + 80 : Ui.popup === "" ? 0 : Theme.drawerOut - 40; easing.type: Easing.BezierSpline; easing.bezierCurve: widen.targetValue > 0 ? Theme.springy : Theme.out }
    }

    readonly property real drop: holder.childrenRect.height
    // Named so the binding reads them: mapToItem alone would not notice a move.
    readonly property rect tab: {
        const moved = [y, progress > 0, from?.x, from?.y];
        if (!from || !moved[1]) return Qt.rect(0, 0, 0, 0);
        const p = from.mapToItem(root, 0, 0);
        return Qt.rect(p.x, p.y, from.width, from.height);
    }
    readonly property real low: (gap + drop) * progress
    // The shoulders wait until the card is clear of what sits beside the button.
    readonly property real wide: spread * Math.max(0, Math.min(1, (low - gap - 24) / 24))
    readonly property real fromX: Theme.mix(tab.x, 0, wide)
    readonly property real toX: Theme.mix(tab.x + tab.width, width, wide)

    width: parent ? parent.width : 0
    implicitHeight: progress > 0 ? Math.max(0, low) : 0
    height: implicitHeight
    visible: progress > 0
    z: -1

    ShaderEffect {
        readonly property real pad: 12
        readonly property real cardTop: Math.min(root.gap, root.low - 32)
        x: -pad
        y: root.tab.y - pad
        width: root.width + 2 * pad
        height: root.low - y + pad
        readonly property size size: Qt.size(width, height)
        readonly property real tabRadius: root.fromRadius
        readonly property real cardRadius: 16
        readonly property real fillet: root.gap
        readonly property real blend: root.joined
        readonly property vector4d tab: Qt.vector4d(root.tab.x - x, pad, root.tab.width, Math.min(root.low, root.gap + 24) - root.tab.y)
        readonly property vector4d card: Qt.vector4d(root.fromX - x, cardTop - y, root.toX - root.fromX, root.low - cardTop)
        readonly property color tabFill: root.fromFill
        readonly property color cardFill: Theme.bg1
        readonly property color line: root.line
        fragmentShader: Theme.shader("joined")
    }
    // The menu rides on the card's bottom edge, so it comes out from under the button.
    Item {
        x: root.fromX
        y: root.gap
        width: root.toX - root.fromX
        height: Math.max(0, root.low - y)
        clip: root.progress < 1 || root.spread !== 1
        Item {
            id: holder
            x: -root.fromX
            y: root.low - root.drop - root.gap
            width: root.width
            height: childrenRect.height
            opacity: Math.max(0, Math.min(1, root.wide * 2 - 0.8))
        }
    }
}
