import QtQuick
import Quickshell
import Quickshell.Wayland

// The empty desktop: the time and the year in dots, and a drag on the wallpaper that selects nothing at all.
PanelWindow {
    required property var modelData

    screen: modelData
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "kw-desk"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Taken in turns, so a new drag never cuts off the last one.
    Repeater {
        id: pool
        model: 3
        Selection {
            anchors.fill: parent
        }
    }

    DotClock {
        id: time
        anchors.fill: parent
        drags: pool
        awake: mouse.containsMouse
    }
    YearDots {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 32
    }

    MouseArea {
        id: mouse
        property int turn: 0
        property Selection held: null

        function drop(): void {
            if (held) held.release();
            held = null;
        }

        anchors.fill: parent
        hoverEnabled: true
        onPressed: mouse => {
            turn = (turn + 1) % pool.count;
            held = pool.itemAt(turn) as Selection;
            held.press(mouse.x, mouse.y);
            time.wake();
        }
        onPositionChanged: mouse => {
            if (held) held.move(mouse.x, mouse.y);
        }
        onReleased: drop()
        onCanceled: drop()
    }
}
