import QtQuick
import qs

// A bar chip that comes and goes: it grows from nothing with a fade, and
// carries its own trailing gap so a hidden one leaves no hole in the row.
Item {
    id: root

    property bool shown: false
    property real gap: 6
    default property alias content: holder.data

    readonly property real full: holder.childrenRect.width + gap
    property real progress: shown ? 1 : 0
    Behavior on progress {
        NumberAnimation { duration: Theme.expand; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.out }
    }

    implicitWidth: full * progress
    implicitHeight: holder.childrenRect.height
    visible: progress > 0
    clip: progress < 1

    Item {
        id: holder
        height: childrenRect.height
        opacity: root.progress
        scale: 0.85 + 0.15 * root.progress
        transformOrigin: Item.Left
    }
}
