import QtQuick
import qs
import qs.components

// A level: a thin track with a knob, and its value beside it. `moved` fires while dragging, `settled` once at the end.
SRow {
    id: root
    property real level: 0       // 0..1
    property real steps: 0       // stops along the track, 0 for none
    property var say: v => Math.round(v * 100) + "%"
    property real track: 260
    signal moved(real v)
    signal settled(real v)

    Item {
        id: slider
        width: root.track
        height: 28
        anchors.verticalCenter: parent.verticalCenter
        activeFocusOnTab: true
        readonly property real shown: Math.max(0, Math.min(1, area.pressed ? area.at : root.level))
        function nudge(d: real): void {
            const v = Math.max(0, Math.min(1, root.level + d * (root.steps > 0 ? 1 / root.steps : 0.05)));
            root.moved(v);
            root.settled(v);
        }
        Keys.onLeftPressed: nudge(-1)
        Keys.onRightPressed: nudge(1)

        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: Qt.rgba(1, 1, 1, 0.14) }
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: knob.x + 9; height: 4; radius: 2; color: Theme.fg0 }
        Rectangle {
            id: knob
            x: slider.shown * (parent.width - width)
            anchors.verticalCenter: parent.verticalCenter
            width: 18; height: 18; radius: 9
            color: Theme.fgHi
        }
        Rectangle { anchors.fill: knob; anchors.margins: -4; radius: 13; color: "transparent"; border.width: 2; border.color: Theme.alpha(Theme.accent, 0.75); visible: slider.activeFocus }
        MouseArea {
            id: area
            property real at: 0
            anchors.fill: parent
            anchors.margins: -4
            cursorShape: Qt.PointingHandCursor
            preventStealing: true
            function take(x: real): void {
                const v = Math.max(0, Math.min(1, (x - 4 - 9) / (slider.width - 18)));
                at = root.steps > 0 ? Math.round(v * root.steps) / root.steps : v;
                root.moved(at);
            }
            onPressed: mouse => take(mouse.x)
            onPositionChanged: mouse => { if (pressed) take(mouse.x); }
            onReleased: root.settled(at)
        }
    }
    T {
        anchors.verticalCenter: parent.verticalCenter
        width: 52
        horizontalAlignment: Text.AlignRight
        text: root.say(slider.shown)
        font.pixelSize: 13
        color: Theme.fg1
        tnum: true
    }
}
