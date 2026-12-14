import QtQuick
import qs

// A list that scrolls once it passes `cap`, with a thin bar that shows only
// when there is more than fits.
Flickable {
    id: root

    property real cap: 250
    default property alias content: holder.data

    width: parent ? parent.width : 0
    height: Math.min(holder.childrenRect.height, cap)
    contentHeight: holder.childrenRect.height
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    flickDeceleration: 4000

    // Scroll just enough to bring an item's bottom edge into view.
    function reveal(item: Item): void {
        const bottom = item.mapToItem(holder, 0, item.height).y;
        if (bottom > contentY + height) contentY = Math.min(bottom - height, Math.max(0, contentHeight - height));
    }

    Item {
        id: holder
        width: root.width
        height: childrenRect.height
    }
    Rectangle {
        parent: root
        visible: root.contentHeight > root.height + 1
        anchors.right: parent.right
        anchors.rightMargin: 1
        y: root.visibleArea.yPosition * root.height
        width: 4
        height: Math.max(24, root.visibleArea.heightRatio * root.height)
        radius: 2
        color: Qt.rgba(1, 1, 1, root.moving ? 0.28 : 0.16)
        Behavior on color { ColorAnimation { duration: Theme.fast } }
    }
}
