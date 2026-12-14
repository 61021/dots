import QtQuick
import Quickshell
import qs

// Tooltip for the item it sits in, only where a widget hides its meaning
// (icon-only buttons, right-click actions, values shown as a glyph).
Item {
    id: root

    property string text: ""
    property bool block: false   // true while the owner is pressed or open

    anchors.fill: parent

    HoverHandler {
        id: hover
    }
    Timer {
        id: delay
        interval: 500
        running: hover.hovered && root.text !== "" && !root.block
        onTriggered: loader.active = true
    }
    Connections {
        target: hover
        function onHoveredChanged() {
            if (!hover.hovered) loader.active = false;
        }
    }
    onBlockChanged: if (block) loader.active = false

    LazyLoader {
        id: loader

        PopupWindow {
            anchor.item: root
            anchor.edges: Edges.Bottom
            anchor.gravity: Edges.Bottom
            anchor.adjustment: PopupAdjustment.SlideX | PopupAdjustment.FlipY
            implicitWidth: bubble.width
            implicitHeight: bubble.height + 6
            color: "transparent"
            visible: true

            Rectangle {
                id: bubble
                y: 6
                width: label.implicitWidth + 16
                height: label.implicitHeight + 10
                radius: 8
                color: Theme.bg1
                border.color: Qt.rgba(1, 1, 1, 0.1)
                border.width: 1

                T {
                    id: label
                    anchors.centerIn: parent
                    text: root.text
                    font.pixelSize: 12
                    elide: Text.ElideNone
                }
            }
        }
    }
}
