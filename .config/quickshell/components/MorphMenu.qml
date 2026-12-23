import QtQuick
import qs

// A menu that grows out of the button that opened it: its card starts as the button's own
// shape, stretches to the full menu, and shrinks back into the button when it folds.
Item {
    id: root

    property bool open: false
    property Item from: null
    property real gap: 8
    default property alias content: holder.data

    property real progress: open ? 1 : 0
    Behavior on progress {
        id: grow
        NumberAnimation { duration: grow.targetValue > 0 ? Theme.morphIn : Ui.popup === "" ? 0 : Theme.morphOut; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.morph }
    }
    readonly property real drop: holder.childrenRect.height
    // Read again as it moves: the button's place can change while the menu is folded.
    readonly property point origin: progress > 0 && from ? from.mapToItem(root, 0, 0) : Qt.point(0, 0)

    width: parent ? parent.width : 0
    implicitHeight: (drop + gap) * progress
    height: implicitHeight
    visible: progress > 0
    z: -1   // it comes out from behind its button, never over it

    Rectangle {
        id: surface
        x: Theme.mix(root.origin.x, 0, root.progress)
        y: Theme.mix(root.origin.y, root.gap, root.progress)
        width: Theme.mix(root.from?.width ?? root.width, root.width, root.progress)
        height: Theme.mix(root.from?.height ?? 0, root.drop, root.progress)
        radius: Theme.mix(root.from?.radius ?? 14, 16, root.progress)
        color: Theme.bg1
        border.width: 1
        border.color: Theme.edge
        opacity: Math.min(1, root.progress * 6)
    }
    // The menu holds still at its final place; the growing card uncovers it.
    Item {
        x: surface.x
        y: Math.max(0, surface.y)
        width: surface.width
        height: Math.max(0, surface.y + surface.height - y)
        clip: root.progress < 1
        Item {
            id: holder
            x: -parent.x
            y: root.gap - parent.y
            width: root.width
            height: childrenRect.height
            opacity: Math.max(0, root.progress * 2.5 - 1.5)
        }
    }
}
