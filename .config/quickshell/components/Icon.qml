import QtQuick
import qs

// A Phosphor icon from icons/ by name; `path` takes a file or image URL instead
// (app icons, tray icons). An SVG renders at the screen's pixel density by
// itself; a bitmap is loaded at one image pixel per screen pixel, or it would
// be read at its logical size and stretched soft on a HiDPI screen.
Image {
    id: root

    property string name: ""
    property string path: ""
    property real size: 16
    readonly property bool vector: path === "" || path.endsWith(".svg")
    readonly property real density: vector ? 1 : Screen.devicePixelRatio

    width: size
    height: size
    source: path !== "" ? (path.startsWith("/") ? "file://" + path : path) : name !== "" ? "file://" + Theme.icon(name) : ""
    sourceSize.width: Math.round(Math.max(width, size) * density)
    sourceSize.height: Math.round(Math.max(height, size) * density)
    fillMode: Image.PreserveAspectFit
    smooth: true
}
