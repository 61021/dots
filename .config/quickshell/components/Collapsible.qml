import QtQuick
import qs

// Content that unfolds in place: its height and the gap above it grow together,
// so a folded one leaves no space behind. It folds quickly; closing the whole menu is instant. Children take the full width.
Item {
    id: root

    property bool open: false
    property real gap: 8
    default property alias content: holder.data

    property real progress: open ? 1 : 0
    Behavior on progress {
        id: grow
        NumberAnimation { duration: grow.targetValue > 0 ? Theme.expand : Ui.popup === "" ? 0 : Theme.menuOut; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.out }
    }

    width: parent ? parent.width : 0
    implicitHeight: (holder.childrenRect.height + gap) * progress
    height: implicitHeight
    visible: progress > 0
    clip: progress < 1

    Item {
        id: holder
        y: root.gap
        width: root.width
        height: childrenRect.height
        opacity: Math.max(0, root.progress * 1.5 - 0.5)
    }
}
