import QtQuick
import qs
import qs.components

// One place in the Quick settings grid. Editing, the grid's drag layer (QuickSettings) takes the presses on
// the grid; a hidden tile (`spare`) is added back with a tap or its plus badge.
// Opening its menu, the tile grows into the menu's card: QuickSettings widens the slot over its row with
// `morph`, the toggle stays on top as the card's header, and the card grows down over the menu.
Item {
    id: root

    property string tile: ""
    property alias sourceComponent: loader.sourceComponent
    property bool editing: false
    property bool spare: false   // in the hidden list: faded, the badge adds it back
    property bool ghosted: false   // the tile being dragged: its place shows as an empty outline

    property bool open: false
    property Component menu: null
    property bool menuReady: false   // keep the menu loaded while it is folded
    property real fullWidth: width
    property real morph: open ? 1 : 0
    Behavior on morph {
        id: grow
        NumberAnimation { duration: grow.targetValue > 0 ? Theme.morphIn : Ui.popup === "" ? 0 : Theme.morphOut; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.morph }
    }
    readonly property real extra: menuLoader.height * morph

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
    Binding { target: loader.item; property: "morph"; value: root.morph; when: loader.item !== null }
    Binding { target: loader.item; property: "extra"; value: root.extra; when: loader.item !== null }
    // The menu holds still at its final place; the growing card uncovers it.
    Item {
        y: root.height
        width: root.width
        height: root.extra
        visible: root.morph > 0
        clip: root.morph < 1
        Loader {
            id: menuLoader
            readonly property string tileId: root.tile
            x: -root.x
            width: root.fullWidth
            height: item?.implicitHeight ?? 0
            active: root.menu !== null && (root.menuReady || root.open || root.morph > 0)
            sourceComponent: root.menu
            opacity: Math.max(0, root.morph * 2.5 - 1.5)
        }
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
