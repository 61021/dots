import QtQuick
import Quickshell

// Light catching the edge of a card: brightest at its top left corner, weaker at the bottom right.
ShaderEffect {
    property real radius: parent.radius
    readonly property real texel: 1 / Screen.devicePixelRatio
    readonly property size size: Qt.size(width, height)

    anchors.fill: parent
    fragmentShader: Quickshell.shellDir + "/shaders/rim.frag.qsb"
}
