import QtQuick
import qs

// A menu row: icon, label, an optional hint line. `picked` marks the current
// choice with a check; `armed` is a destructive row waiting for its second click.
Btn {
    id: root

    property string icon: ""
    property string label: ""
    property string sub: ""
    property bool picked: false
    property bool checkable: false
    property bool danger: false
    property bool armed: false

    width: parent ? parent.width : 0
    implicitHeight: sub !== "" ? 48 : 36
    height: implicitHeight
    radius: 10
    base: armed ? Theme.alpha(Theme.error, 0.16) : picked ? Theme.alpha(Theme.success, 0.07) : "transparent"
    hoverTint: armed ? Theme.alpha(Theme.error, 0) : danger ? Theme.alpha(Theme.error, 0.08) : Qt.rgba(1, 1, 1, 0.06)
    Behavior on color { ColorAnimation { duration: Theme.fast } }

    Icon {
        id: glyph
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        name: root.icon + (root.picked ? "-active" : "")
        opacity: root.picked ? 1 : 0.85
    }
    Column {
        anchors.left: glyph.right
        anchors.leftMargin: 12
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
        width: root.checkable ? 16 : 0
        name: "qs-check-active"
        size: 14
        opacity: root.picked ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
    }
}
