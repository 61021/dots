import QtQuick
import qs

// A menu row: icon, label, an optional hint line. `picked` marks the current
// choice with a check; `armed` is a destructive row waiting for its second click.
Btn {
    id: root

    property string icon: ""
    property string iconPath: ""   // an image instead of a named icon
    property bool submenu: false   // opens another level: a caret on the right
    property string label: ""
    property string sub: ""
    property bool picked: false
    property bool checkable: false
    property bool danger: false
    property bool armed: false

    width: parent ? parent.width : 0
    implicitHeight: sub !== "" ? 48 : 36
    height: implicitHeight
    radius: 8   // a menu card's 16, less its 8 of padding
    base: armed ? Theme.alpha(Theme.error, 0.16) : picked ? Theme.alpha(Theme.success, 0.07) : "transparent"
    hoverTint: armed ? Theme.alpha(Theme.error, 0) : danger ? Theme.alpha(Theme.error, 0.08) : Qt.rgba(1, 1, 1, 0.06)
    Behavior on color { ColorAnimation { duration: Theme.fast } }

    Icon {
        id: glyph
        readonly property bool has: root.icon !== "" || root.iconPath !== ""
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        width: has ? 16 : 0
        visible: has
        name: root.icon !== "" ? root.icon + (root.picked ? "-active" : "") : ""
        path: root.iconPath
        opacity: root.picked ? 1 : 0.85
    }
    Column {
        anchors.left: glyph.right
        anchors.leftMargin: glyph.has ? 12 : 0
        anchors.right: check.left
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        T {
            width: parent.width
            text: root.label
            color: root.armed ? Theme.error : root.picked ? Theme.fgHi : Theme.fg0
            font.styleName: root.armed || root.picked ? "SemiBold" : "Regular"
        }
        T {
            width: parent.width
            visible: root.sub !== ""
            text: root.sub
            font.pixelSize: 11
            color: Theme.fg1
        }
    }
    Icon {
        id: check
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        width: root.checkable || root.submenu ? 16 : 0
        name: root.submenu ? "caret-right" : "qs-check-active"
        size: root.submenu ? 12 : 14
        opacity: root.submenu ? 0.75 : root.picked ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
    }
}
