import QtQuick
import qs
import qs.components

// One place in the Quick settings grid: the toggle itself, and in edit mode a layer on top that
// takes the taps (pick to swap, or add a hidden one) with a round badge to hide or add it.
Item {
    id: root

    property string tile: ""
    property alias sourceComponent: loader.sourceComponent
    property bool editing: false
    property bool selected: false
    property bool spare: false   // in the hidden list: faded, and the badge adds it back

    signal tapped
    signal badge

    height: 52

    Loader {
        id: loader
        anchors.fill: parent
        enabled: !root.editing
        opacity: root.spare ? 0.5 : 1
    }
    Rectangle {
        anchors.fill: parent
        radius: 14
        visible: root.editing
        color: root.selected ? Qt.rgba(1, 1, 1, 0.06) : "transparent"
        border.width: root.selected ? 2 : 0
        border.color: Theme.accent
    }
    MouseArea {
        anchors.fill: parent
        visible: root.editing
        cursorShape: Qt.PointingHandCursor
        onClicked: root.tapped()
    }
    Rectangle {
        visible: root.editing
        x: parent.width - width + 6
        y: -6
        width: 20
        height: 20
        radius: 10
        color: badgeArea.containsMouse ? Theme.bg2 : Theme.bg1
        border.width: 1
        border.color: Theme.borderHard
        Icon {
            anchors.centerIn: parent
            name: root.spare ? "plus" : "minus"
            size: 11
        }
        MouseArea {
            id: badgeArea
            anchors.fill: parent
            anchors.margins: -4
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.badge()
        }
    }
}
