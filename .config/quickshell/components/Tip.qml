import QtQuick
import Quickshell
import qs

// Tooltip for the item it sits in, only where a widget hides its meaning
// (icon-only buttons, right-click actions, values shown as a glyph).
// It watches the pointer itself, unless the owner already does: an item with a
// hover handler takes hover away from a MouseArea lying under it, so a button
// passes its own `hovered` in and sets `managed`.
Item {
    id: root

    property string text: ""
    property bool block: false     // true while the owner is pressed or open
    property bool managed: false
    property bool hovered: own.hovered

    anchors.fill: parent

    HoverHandler {
        id: own
        enabled: !root.managed
    }
    Timer {
        id: delay
        interval: Ui.tipWarm ? 0 : 500
        running: root.hovered && root.text !== "" && !root.block
        onTriggered: {
            loader.active = true;
            Ui.tipWarm = true;
            Ui.tipCool.stop();
        }
    }
    function hide(): void {
        if (loader.active) Ui.tipCool.restart();
        loader.active = false;
    }
    onHoveredChanged: if (!hovered) hide()
    onBlockChanged: if (block) hide()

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
