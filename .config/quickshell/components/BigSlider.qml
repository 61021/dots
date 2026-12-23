import QtQuick
import qs

// A big bar like iOS Control Center: no knob, the fill is the level and the
// icon sits inside it. `value` and `moved` are fractions from 0 to 1. The fill
// follows the pointer directly; a change from outside (keys, scroll) eases in.
Item {
    id: root

    property real value: 0
    property real from: 0
    property string icon: ""
    property string iconPath: ""     // an app icon instead of a named one
    property string label: ""        // a name after the icon (an app, a microphone)
    property bool iconTappable: false
    property bool showValue: area.containsMouse || dragging || (activeFocus && Ui.keyNav) || linger.running
    Timer { id: linger; interval: 950 }
    onValueChanged: if (visible && Ui.popup === "qs") linger.restart()
    property var valueText: v => Math.round(v * 100) + "%"
    property bool inset: false   // inside a menu card: one step lighter, the rows' radius
    readonly property bool dragging: area.pressed

    signal moved(real v)
    signal iconClicked

    readonly property real r: inset ? 8 : 20
    property real dragValue: 0
    // No easing on outside changes: they come from volume keys and arrow keys.
    property real shown: area.pressed ? dragValue : value

    // Inside a menu: a slimmer level on a dark well, so it never reads as a row or a button.
    implicitHeight: inset ? 36 : 40

    readonly property bool navigable: true
    readonly property real radius: r
    function nudge(d: real): void {
        moved(Math.max(from, Math.min(1, Math.round((value + d) * 100) / 100)));
    }
    Keys.onLeftPressed: nudge(-0.05)
    Keys.onRightPressed: nudge(0.05)

    Rectangle {
        anchors.fill: parent
        radius: root.r
        color: root.inset ? (area.containsMouse || area.pressed ? "#0b0b0b" : "#0e0e0e") : area.containsMouse || area.pressed ? Theme.alpha(Theme.accent, 0.14) : Theme.fill
        border.width: root.inset ? 0 : 1
        border.color: Theme.edge
        Behavior on color { ColorAnimation { duration: Theme.fast } }
    }
    Rectangle {
        x: 1
        y: 1
        height: parent.height - 2
        width: Math.max(0, root.shown * (parent.width - 2))
        radius: root.r - 1
        color: area.containsMouse || area.pressed ? Qt.rgba(1, 1, 1, 0.42) : Qt.rgba(1, 1, 1, 0.34)
        Behavior on color { ColorAnimation { duration: Theme.fast } }
    }
    // Inside a menu the icon and name sit on the rows' own columns.
    Icon {
        id: glyph
        x: root.inset ? 9 : 17
        anchors.verticalCenter: parent.verticalCenter
        visible: root.icon !== "" || root.iconPath !== ""
        name: root.icon
        path: root.iconPath
        size: 18
    }
    T {
        x: root.inset ? 38 : 46
        width: parent.width - x - (root.showValue ? 56 : 14)
        anchors.verticalCenter: parent.verticalCenter
        visible: root.label !== ""
        text: root.label
    }
    T {
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        visible: root.showValue
        text: root.valueText(root.shown)
        color: Theme.fgHi
        tnum: true
    }
    Ring {}
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        function at(x: real): real {
            return Math.max(root.from, Math.min(1, x / width));
        }
        onPressed: mouse => {
            root.dragValue = at(mouse.x);
            root.moved(root.dragValue);
        }
        onPositionChanged: mouse => {
            if (!pressed) return;
            root.dragValue = at(mouse.x);
            root.moved(root.dragValue);
        }
        onWheel: wheel => root.moved(Math.max(root.from, Math.min(1, root.value + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))))
    }
    // The icon mutes: a click there never moves the level.
    MouseArea {
        x: 0
        width: root.inset ? 32 : 44
        height: parent.height
        visible: root.iconTappable
        cursorShape: Qt.PointingHandCursor
        onClicked: root.iconClicked()
    }
}
