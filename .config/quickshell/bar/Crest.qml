import QtQuick
import QtQuick.Shapes
import qs

// The middle of the bar rising to the screen's top edge, eased in and out at both ends.
Shape {
    id: root

    property real rise: 8
    property real shoulder: 44

    height: rise + 4   // laps over the card so no seam shows
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        strokeWidth: -1
        fillColor: Theme.bg0
        startX: 0
        startY: root.rise
        PathCubic {
            x: root.shoulder; y: 0
            control1X: root.shoulder * 0.5; control1Y: root.rise
            control2X: root.shoulder * 0.5; control2Y: 0
        }
        PathLine { x: root.width - root.shoulder; y: 0 }
        PathCubic {
            x: root.width; y: root.rise
            control1X: root.width - root.shoulder * 0.5; control1Y: 0
            control2X: root.width - root.shoulder * 0.5; control2Y: root.rise
        }
        PathLine { x: root.width; y: root.height }
        PathLine { x: 0; y: root.height }
    }
}
