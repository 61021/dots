import QtQuick
import QtQuick.Shapes
import qs
import qs.components

// One drawn mark: { kind, color, size, pts: [{x, y}...], text, n }, in screen coordinates.
Item {
    id: root

    required property var mark
    property Item still: null
    property bool fresh: false

    readonly property var a: mark.pts[0]
    readonly property var b: mark.pts[mark.pts.length - 1]
    readonly property string kind: mark.kind
    readonly property real w: [3, 5, 8][mark.size]

    // A tapered shaft into a solid head, one outline so a clear colour never doubles up.
    function arrow(): string {
        const len = Math.hypot(b.x - a.x, b.y - a.y);
        if (len < 2) return "";
        const ux = (b.x - a.x) / len, uy = (b.y - a.y) / len;
        const head = Math.min(w * 4.2, len * 0.6);
        const at = (d, s) => (a.x + ux * d - uy * s).toFixed(2) + "," + (a.y + uy * d + ux * s).toFixed(2);
        return "M" + [at(0, w * 0.2), at(len - head * 0.86, w * 0.5), at(len - head, head * 0.5), at(len, 0),
                      at(len - head, -head * 0.5), at(len - head * 0.86, -w * 0.5), at(0, -w * 0.2)].join(" L") + " Z";
    }
    // Quadratics through the midpoints: a smooth line from jittery points.
    function stroke(): string {
        const p = mark.pts;
        let d = `M${p[0].x},${p[0].y}`;
        for (let i = 1; i < p.length - 1; i++)
            d += ` Q${p[i].x},${p[i].y} ${(p[i].x + p[i + 1].x) / 2},${(p[i].y + p[i + 1].y) / 2}`;
        return d + ` L${b.x + (p.length === 1 ? 0.01 : 0)},${b.y}`;
    }

    Loader {
        active: ["arrow", "pen", "marker"].includes(root.kind)
        sourceComponent: Shape {
            preferredRendererType: Shape.CurveRenderer
            // The marker's clear colour goes on the whole layer, so it stays even where it crosses itself.
            opacity: root.kind === "marker" ? 0.4 : 1
            ShapePath {
                strokeColor: root.mark.color
                strokeWidth: root.kind === "arrow" ? 1.5 : root.kind === "marker" ? root.w * 4 : root.w
                fillColor: root.kind === "arrow" ? root.mark.color : "transparent"
                capStyle: root.kind === "marker" ? ShapePath.FlatCap : ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathSvg { path: root.kind === "arrow" ? root.arrow() : root.stroke() }
            }
        }
    }
    Loader {
        active: root.kind === "box"
        sourceComponent: Rectangle {
            x: Math.min(root.a.x, root.b.x)
            y: Math.min(root.a.y, root.b.y)
            width: Math.abs(root.b.x - root.a.x)
            height: Math.abs(root.b.y - root.a.y)
            radius: 6
            color: "transparent"
            border.width: root.w
            border.color: root.mark.color
        }
    }
    // One screen pixel per block, never an average of the text under it.
    Loader {
        active: root.kind === "hide"
        sourceComponent: ShaderEffectSource {
            x: Math.min(root.a.x, root.b.x)
            y: Math.min(root.a.y, root.b.y)
            width: Math.max(1, Math.abs(root.b.x - root.a.x))
            height: Math.max(1, Math.abs(root.b.y - root.a.y))
            sourceItem: root.still
            sourceRect: Qt.rect(x, y, width, height)
            textureSize: Qt.size(Math.max(1, Math.ceil(width / 14)), Math.max(1, Math.ceil(height / 14)))
            smooth: false
        }
    }
    Loader {
        active: root.kind === "text"
        sourceComponent: T {
            x: root.a.x
            y: root.a.y
            text: root.mark.text
            color: root.mark.color
            font.pixelSize: [18, 26, 38][root.mark.size]
            font.styleName: "SemiBold"
            elide: Text.ElideNone
            renderType: Text.QtRendering
            style: Text.Outline
            styleColor: Qt.rgba(0, 0, 0, 0.35)
        }
    }
    Loader {
        active: root.kind === "step"
        sourceComponent: Rectangle {
            id: badge
            readonly property bool light: color.hslLightness > 0.6
            width: [24, 32, 44][root.mark.size]
            height: width
            x: root.a.x - width / 2
            y: root.a.y - width / 2
            radius: width / 2
            color: root.mark.color
            border.width: 2
            border.color: light ? Qt.rgba(0, 0, 0, 0.35) : "#fafafa"
            T {
                anchors.centerIn: parent
                text: root.mark.n
                color: badge.light ? "#000000" : "#fafafa"
                font.pixelSize: badge.width * 0.5
                font.styleName: "Bold"
            }
            NumberAnimation on scale {
                running: root.fresh
                alwaysRunToEnd: true
                from: 0.6
                to: 1
                duration: 160
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.out
            }
        }
    }
}
