import QtQuick
import Quickshell

// Light catching the edge of a card: brightest at its top left corner, weaker at the bottom right.
ShaderEffect {
    property real radius: parent.radius
    property real tight: 4   // higher keeps the light closer to the corners
    readonly property real texel: 1 / Screen.devicePixelRatio
    readonly property size size: Qt.size(width, height)

    anchors.fill: parent
    fragmentShader: Quickshell.shellDir + "/shaders/rim2.frag.qsb"
}
