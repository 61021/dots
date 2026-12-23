import QtQuick
import QtQuick.Effects

// What the glass looks through, kept as two textures: as it is, and blurred.
// They redraw only when the source changes. Never drawn itself.
Item {
    id: root

    property alias source: sharpTex.sourceItem
    property alias sharp: sharpTex
    property alias soft: softTex
    property int blur: 52

    ShaderEffectSource {
        id: sharpTex
        width: root.width
        height: root.height
        hideSource: true
        visible: false
    }
    MultiEffect {
        id: blurred
        width: root.width
        height: root.height
        source: sharpTex
        autoPaddingEnabled: false
        blurEnabled: true
        blur: 1
        blurMax: root.blur
        visible: false
    }
    ShaderEffectSource {
        id: softTex
        width: root.width
        height: root.height
        sourceItem: blurred
        visible: false
    }
}
