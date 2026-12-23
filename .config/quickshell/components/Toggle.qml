import QtQuick
import qs

// GNOME quick toggle: the main part switches, and for toggles with a menu a
// separate arrow opens it under the row. `icon` is a name in icons/; the on
// state fades to its green -active twin.
Dimmable {
    id: root

    property string icon: ""
    property string title: ""
    property color accent: Theme.success
    property bool activeIcon: true
    property string sub: ""
    property bool on: false
    property bool busy: false
    property string menu: ""
    property string tip: ""
    readonly property bool open: menu !== "" && Ui.view === menu

    // Its open menu (components/Drawer.qml) draws one ground under both, in these colours.
    property real joined: 0
    readonly property color solid: on ? Qt.rgba(accent.r * 0.1, accent.g * 0.1, accent.b * 0.1, 1) : Theme.bg1
    readonly property color line: on ? Theme.alpha(accent, 0.35) : Qt.rgba(1, 1, 1, 0.16)

    signal clicked
    signal rightClicked
    signal held   // a long press: Quick settings starts editing its grid

    dimmed: Ui.view !== "" && !open && joined === 0
    passRight: menu !== "" ? 37 : 0   // another menu's arrow switches straight to it
    implicitHeight: 52
    scale: joined > 0 ? 1 : (mainArea.pressed && mainArea.containsMouse) || (arrowArea.pressed && arrowArea.containsMouse) ? 0.988 : 1
    Behavior on scale {
        id: give
        NumberAnimation { duration: give.targetValue < 1 ? 100 : 160; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.out }
    }

    Rectangle {
        anchors.fill: parent
        visible: root.joined === 0
        radius: 14
        color: root.on ? Theme.alpha(root.accent, 0.1) : Theme.bg1
        border.width: 1
        border.color: root.open ? (root.on ? Theme.alpha(root.accent, 0.55) : Qt.rgba(1, 1, 1, 0.28)) : root.on ? Theme.alpha(root.accent, 0.3) : Theme.edge
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        Behavior on border.color { ColorAnimation { duration: Theme.fast } }
    }

    // Main part.
    Rectangle {
        id: main
        x: 1
        y: 1
        width: parent.width - 2 - (root.menu !== "" ? arrow.width : 0)
        height: parent.height - 2
        topLeftRadius: 13
        bottomLeftRadius: 13
        topRightRadius: root.menu !== "" ? 0 : 13
        bottomRightRadius: root.menu !== "" ? 0 : 13
        color: mainArea.pressed ? Qt.rgba(1, 1, 1, 0.09) : mainHover.hovered ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(1, 1, 1, 0)
        Behavior on color { ColorAnimation { duration: Theme.fast } }

        readonly property bool navigable: true
        Keys.onReturnPressed: root.clicked()
        Keys.onEnterPressed: root.clicked()
        Keys.onSpacePressed: root.clicked()
        Rectangle {
            anchors.fill: parent
            topLeftRadius: parent.topLeftRadius
            bottomLeftRadius: parent.bottomLeftRadius
            topRightRadius: parent.topRightRadius
            bottomRightRadius: parent.bottomRightRadius
            color: "transparent"
            border.width: 2
            border.color: Theme.alpha(Theme.accent, 0.75)
            visible: main.activeFocus && Ui.keyNav
        }

        HoverHandler {
            id: mainHover
        }
        MouseArea {
            id: mainArea
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => mouse.button === Qt.RightButton ? root.rightClicked() : root.clicked()
            onPressAndHold: mouse => { if (mouse.button === Qt.LeftButton) root.held(); }
        }
        Tip {
            text: root.tip
            managed: true
            hovered: mainHover.hovered
            block: mainArea.pressed
        }

        Item {
            id: glyph
            x: 15
            anchors.verticalCenter: parent.verticalCenter
            width: 18
            height: 18
            Icon {
                anchors.fill: parent
                name: root.icon
                size: 18
                opacity: root.on ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            }
            Icon {
                anchors.fill: parent
                name: root.icon + (root.activeIcon && root.accent === Theme.success ? "-active" : "")
                size: 18
                opacity: root.on ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            }
        }
        Column {
            anchors.left: glyph.right
            anchors.leftMargin: 12
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            T {
                width: parent.width
                text: root.title
                color: Theme.fgHi
                font.styleName: "SemiBold"
            }
            T {
                id: subLabel
                width: parent.width
                text: root.sub
                font.pixelSize: 11
                color: root.busy ? Theme.fgHi : root.on ? root.accent : Theme.fg1
                Behavior on color { ColorAnimation { duration: Theme.fast } }
                SequentialAnimation on opacity {
                    running: root.busy
                    loops: Animation.Infinite
                    alwaysRunToEnd: true
                    NumberAnimation { to: 0.45; duration: 700; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
                }
            }
        }
    }

    // Arrow: opens the toggle's menu.
    Rectangle {
        id: arrow
        visible: root.menu !== ""
        anchors.right: parent.right
        anchors.rightMargin: 1
        y: 1
        width: 36
        height: parent.height - 2
        topRightRadius: 13
        bottomRightRadius: 13
        color: arrowArea.pressed ? Qt.rgba(1, 1, 1, 0.11) : arrowHover.hovered ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(1, 1, 1, 0)
        Behavior on color { ColorAnimation { duration: Theme.fast } }

        // Reachable while dimmed too: it switches straight to its own menu.
        readonly property bool navigable: true
        readonly property bool navWhenDimmed: true
        Keys.onReturnPressed: Ui.setView(root.menu)
        Keys.onEnterPressed: Ui.setView(root.menu)
        Keys.onSpacePressed: Ui.setView(root.menu)
        Rectangle {
            anchors.fill: parent
            topRightRadius: 13
            bottomRightRadius: 13
            color: "transparent"
            border.width: 2
            border.color: Theme.alpha(Theme.accent, 0.75)
            visible: arrow.activeFocus && Ui.keyNav
        }

        Rectangle {
            width: 1
            height: parent.height
            opacity: 1 - root.joined
            color: root.on ? Theme.alpha(root.accent, 0.25) : Theme.edge
            Behavior on color { ColorAnimation { duration: Theme.fast } }
        }
        Icon {
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: -1
            name: "caret-right"
            size: 12
            opacity: 0.75
            rotation: root.open ? 90 : 0
            Behavior on rotation {
                NumberAnimation { duration: Theme.expand; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.out }
            }
        }
        HoverHandler {
            id: arrowHover
        }
        MouseArea {
            id: arrowArea
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: Ui.setView(root.menu)
            onPressAndHold: root.held()
        }
    }
}
