import QtQuick
import qs

// A menu that pours out of the button that opened it: a drop leaves the button's lower edge, hangs on
// by a neck, lets go and spreads into the menu's card. Folding draws it back in. The button never moves.
// The shape is shaders/drop.frag; rebuild it with
// (under a new name to see it live: Qt keeps the old one, by path, until the shell restarts)
// /usr/lib/qt6/bin/qsb --glsl "300 es,330" -o shaders/drop.frag.qsb shaders/drop.frag
Item {
    id: root

    property bool open: false
    property Item from: null
    property color fromFill: Theme.bg1
    property color fromEdge: Theme.edge
    property real fromRadius: 14
    property real gap: 8
    default property alias content: holder.data

    property real progress: open ? 1 : 0
    Behavior on progress {
        id: grow
        NumberAnimation { duration: grow.targetValue > 0 ? Theme.pourIn : Ui.popup === "" ? 0 : Theme.pourOut; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.pour }
    }
    function part(from: real, to: real): real {
        const t = Math.max(0, Math.min(1, (progress - from) / (to - from)));
        return t * t * (3 - 2 * t);
    }

    readonly property real drop: holder.childrenRect.height
    // Named so the binding reads them: mapToItem alone would not notice a move.
    readonly property rect source: {
        const moved = [y, progress > 0, from?.x, from?.y];
        if (!from || !moved[1]) return Qt.rect(0, 0, 0, 0);
        const p = from.mapToItem(root, 0, 0);
        return Qt.rect(p.x, p.y, from.width, from.height);
    }
    // It falls first, then spreads, so it is clear of the tile beside its button before it widens.
    readonly property real fall: part(0, 0.75)
    readonly property real spread: part(0.2, 1)
    readonly property real dropW: Math.min(source.width * 0.6, 84)
    readonly property rect card: Qt.rect(
        Theme.mix(source.x + (source.width - dropW) / 2, 0, spread),
        Theme.mix(source.y + source.height - 32, gap, fall),
        Theme.mix(dropW, width, spread),
        Theme.mix(28, drop, part(0.1, 1)))

    width: parent ? parent.width : 0
    implicitHeight: progress > 0 ? Math.max(0, card.y + card.height) : 0
    height: implicitHeight
    visible: progress > 0
    z: 1

    ShaderEffect {
        readonly property real pad: 4
        x: -pad
        y: root.source.y - pad
        width: root.width + 2 * pad
        height: root.card.y + root.card.height - y + pad
        readonly property size size: Qt.size(width, height)
        readonly property real neck: Math.min(64, root.source.width * 0.8) * root.part(0, 0.15) * (1 - root.part(0.35, 1))
        readonly property real srcRadius: root.fromRadius
        readonly property real cardRadius: 16
        readonly property real free: root.part(0.6, 0.95)
        readonly property vector4d src: Qt.vector4d(root.source.x - x, root.source.y - y, root.source.width, root.source.height)
        readonly property vector4d card: Qt.vector4d(root.card.x - x, root.card.y - y, root.card.width, root.card.height)
        readonly property color srcFill: root.fromFill
        readonly property color srcEdge: root.fromEdge
        readonly property color cardFill: Theme.bg1
        readonly property color cardEdge: Theme.borderSoft
        fragmentShader: Theme.shader("drop")
    }
    Item {
        // Never over the button: its hidden menu would take a second click meant to close it.
        x: root.card.x
        y: Math.max(0, root.card.y)
        width: root.card.width
        height: Math.max(0, root.card.y + root.card.height - y)
        clip: root.progress < 1
        Item {
            id: holder
            x: (parent.width - width) / 2
            y: root.card.y - parent.y
            width: root.width
            height: childrenRect.height
            transformOrigin: Item.Top
            scale: 0.92 + 0.08 * root.spread
            opacity: root.part(0.72, 1)
        }
    }
}
