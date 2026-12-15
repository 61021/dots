import QtQuick
import qs

// Green means on. The knob slides.
Rectangle {
    id: root

    property bool on: false
    signal toggled

    implicitWidth: 38
    implicitHeight: 22
    radius: 11
    readonly property bool navigable: true
    Keys.onReturnPressed: toggled()
    Keys.onEnterPressed: toggled()
    Keys.onSpacePressed: toggled()
    color: on ? (area.containsMouse ? Qt.lighter(Theme.success, 1.12) : Theme.success) : Qt.rgba(1, 1, 1, area.containsMouse ? 0.2 : 0.14)
    Behavior on color { ColorAnimation { duration: Theme.fast } }

    Rectangle {
        x: root.on ? root.width - width - 3 : 3
        anchors.verticalCenter: parent.verticalCenter
        width: 16
        height: 16
        radius: 8
        color: Theme.fgHi
        Behavior on x {
            NumberAnimation { duration: Theme.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.out }
        }
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: -3
        radius: height / 2
        color: "transparent"
        border.width: 2
        border.color: Theme.alpha(Theme.accent, 0.75)
        visible: root.activeFocus && Ui.keyNav
    }
    MouseArea {
        id: area
        anchors.fill: parent
        anchors.margins: -4
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled()
    }
}
