import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// The floating top bar, one per monitor (bar/BarCard.qml). A click anywhere on it closes an open menu.
PanelWindow {
    id: bar

    required property var modelData
    screen: modelData

    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: 44
    exclusiveZone: 44
    color: "transparent"
    WlrLayershell.namespace: "kw-bar"
    WlrLayershell.layer: WlrLayer.Top

    MouseArea {
        anchors.fill: parent
        onPressed: Ui.close()
    }

    // Only the wallpaper is ever behind the bar: windows stop below it and a fullscreen one covers it.
    Image {
        id: wall
        width: bar.modelData.width
        height: bar.modelData.height
        visible: false
        source: Wall.paths[bar.modelData.name] ? "file://" + Wall.paths[bar.modelData.name] : ""
        sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
    Backdrop {
        id: behind
        width: wall.width
        height: wall.height
        source: wall
    }

    BarCard {
        x: 18
        y: 8
        width: parent.width - 36
        monitor: bar.modelData.name
        backdrop: behind
    }
}
