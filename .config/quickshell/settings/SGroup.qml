import QtQuick
import qs
import qs.components

// A titled card of rows. The hairlines between rows are the card showing through the 1 px gaps.
Column {
    id: root

    property string title: ""
    property string note: ""
    property alias aside: corner.data   // a small control at the title's right
    default property alias rows: col.data

    width: parent ? parent.width : 0
    spacing: 10

    Item {
        width: parent.width
        height: Math.max(heading.implicitHeight, corner.childrenRect.height)
        visible: root.title !== ""
        Column {
            id: heading
            width: parent.width - corner.childrenRect.width - 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            T { x: 2; width: parent.width; text: root.title; font.pixelSize: 14; font.styleName: "SemiBold"; color: Theme.fgHi }
            T { x: 2; width: parent.width; visible: text !== ""; text: root.note; font.pixelSize: 12; color: Theme.fg1; wrapMode: Text.Wrap; elide: Text.ElideNone }
        }
        Item {
            id: corner
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: childrenRect.width
            height: childrenRect.height
        }
    }
    Rectangle {
        width: parent.width
        height: col.implicitHeight
        radius: 14
        color: Theme.bg2
        visible: height > 0
        Column {
            id: col
            width: parent.width
            spacing: 1
        }
    }
}
