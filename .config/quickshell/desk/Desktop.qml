import QtQuick
import Quickshell
import Quickshell.Wayland

// The empty desktop: drag on the wallpaper to select nothing at all.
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

    MouseArea {
        property int turn: 0
        property Selection held: null

        function drop(): void {
            if (held) held.release();
            held = null;
        }

        anchors.fill: parent
        onPressed: mouse => {
            turn = (turn + 1) % pool.count;
            held = pool.itemAt(turn) as Selection;
            held.press(mouse.x, mouse.y);
        }
        onPositionChanged: mouse => {
            if (held) held.move(mouse.x, mouse.y);
        }
        onReleased: drop()
        onCanceled: drop()
    }
}
