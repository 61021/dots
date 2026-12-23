import QtQuick
import qs
import qs.components

// One place in the Quick settings grid. Editing, the grid's drag layer (QuickSettings) takes the presses on
// the grid; a hidden tile (`spare`) is added back with a tap or its plus badge.
Item {
    id: root

    property string tile: ""
    property alias sourceComponent: loader.sourceComponent
    readonly property alias toggle: loader.item
    property bool editing: false
    property bool spare: false   // in the hidden list: faded, the badge adds it back
    property bool ghosted: false   // the tile being dragged: its place shows as an empty outline

    signal tapped
    signal held   // a long press on the toggle: start editing

    height: 52

    Loader {
        id: loader
        readonly property string tileId: root.tile
        anchors.fill: parent
        enabled: !root.editing
        opacity: root.ghosted ? 0 : root.spare ? 0.5 : 1
    }
    Connections {
        target: loader.item
        ignoreUnknownSignals: true
        function onHeld(): void { root.held(); }
    }
    Rectangle {
        anchors.fill: parent
        radius: 14
        visible: root.ghosted
        color: Qt.rgba(1, 1, 1, 0.03)
        border.width: 1
        border.color: Theme.borderHard
    }
    MouseArea {
        anchors.fill: parent
        visible: root.spare
        cursorShape: Qt.PointingHandCursor
        onClicked: root.tapped()
    }
    Rectangle {
        visible: root.editing && !root.ghosted
        x: parent.width - width + 6
        y: -6
        width: 20
        height: 20
        radius: 10
        color: Theme.bg1
        border.width: 1
        border.color: Theme.borderHard
        Icon {
            anchors.centerIn: parent
            name: root.spare ? "plus" : "minus"
            size: 11
        }
    }
}
