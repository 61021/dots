import QtQuick
import Quickshell.Widgets

// A picture with rounded corners, loaded at the size it is drawn.
ClippingRectangle {
    id: root
    property url source
    color: "transparent"
    Image {
        anchors.fill: parent
        source: root.source
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: 480
    }
}
