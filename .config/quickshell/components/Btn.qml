import QtQuick
import qs

// A clickable surface: hand cursor, a tint that fades in on hover and press,
// and a tooltip when `tip` is set. Children draw over the tint.
Rectangle {
    id: root

    property color base: "transparent"
    property color hoverTint: Qt.rgba(1, 1, 1, 0.06)
    property color pressTint: Qt.rgba(1, 1, 1, 0.1)
    property string tip: ""
    property bool lit: false   // held in the pressed look (its menu is open)
    property bool wheelEnabled: false
    // Arrow keys and Tab stop here (Menus.qml walks the open card for these).
    property bool navigable: true
    readonly property bool hovered: hover.hovered
    readonly property bool pressed: area.pressed

    signal clicked
    signal rightClicked
    signal middleClicked
    signal wheel(int steps)

    color: base
    radius: 8
    // A slight give under the press, about 2 px whatever the size; quick back on release.
    scale: area.pressed && area.containsMouse ? Math.max(0.985, 1 - 4 / Math.max(width, 1)) : 1
    Behavior on scale {
        id: give
        NumberAnimation { duration: give.targetValue < 1 ? 100 : 160; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.out }
    }
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Keys.onSpacePressed: clicked()

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius
        color: area.pressed || root.lit ? root.pressTint : hover.hovered ? root.hoverTint : Theme.alpha(root.hoverTint, 0)
        Behavior on color {
            ColorAnimation { duration: Theme.fast }
        }
    }

    // Hover comes from a handler on the button itself, so it holds over any
    // child (an icon with its own tooltip) and clears the moment the pointer leaves.
    HoverHandler {
        id: hover
    }
    MouseArea {
        id: area
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) root.rightClicked();
            else if (mouse.button === Qt.MiddleButton) root.middleClicked();
            else root.clicked();
        }
        onWheel: wheel => {
            if (!root.wheelEnabled) {
                wheel.accepted = false;
                return;
            }
            const d = wheel.angleDelta.y;
            if (d !== 0) root.wheel(d > 0 ? 1 : -1);
        }
    }

    Ring {}
    Tip {
        text: root.tip
        managed: true
        hovered: hover.hovered
        block: area.pressed || root.lit
    }
}
