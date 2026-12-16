import QtQuick
import QtQuick.Shapes
import qs

// A small turning arc for work in progress.
Item {
    id: root

    property real size: 14
    property color color: Theme.accent
    property bool running: visible

    implicitWidth: size
    implicitHeight: size

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Theme.alpha(root.color, 0.18)
            strokeWidth: 2
            fillColor: "transparent"
            PathAngleArc { centerX: root.size / 2; centerY: root.size / 2; radiusX: root.size / 2 - 1; radiusY: root.size / 2 - 1; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
            strokeColor: root.color
            strokeWidth: 2
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: root.size / 2; centerY: root.size / 2; radiusX: root.size / 2 - 1; radiusY: root.size / 2 - 1; startAngle: -90; sweepAngle: 100 }
        }
        RotationAnimator on rotation {
            running: root.running
            from: 0
            to: 360
            duration: 800
            loops: Animation.Infinite
        }
    }
}
