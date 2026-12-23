import QtQuick
import Quickshell
import qs

// A piece of glass over `backdrop`: its edge bends what is behind it, its middle blurs it.
ShaderEffect {
    id: root

    required property Backdrop backdrop
    property point at: Qt.point(0, 0)   // where this piece sits on the backdrop
    property real radius: 18
    property real bezel: 14
    property real depth: 14
    property real cap: 0.46    // the brightest the glass gets behind white text
    property real tint: 0.12

    readonly property real texel: 1 / Screen.devicePixelRatio
    readonly property var sharp: backdrop.sharp
    readonly property var soft: backdrop.soft
    readonly property size size: Qt.size(width, height)
    readonly property point origin: at
    readonly property size back: Qt.size(backdrop.width, backdrop.height)

    fragmentShader: Quickshell.shellDir + "/shaders/glass.frag.qsb"
}
