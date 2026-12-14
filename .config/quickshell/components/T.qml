import QtQuick
import qs

Text {
    property bool tnum: false

    // Weights go by style name ("Medium", "SemiBold", "Bold"): Qt files every IBM
    // Plex Sans face under weight 400, so font.weight picks Regular each time.
    color: Theme.fg0
    font.family: Theme.font
    font.pixelSize: 13
    font.features: tnum ? ({ "tnum": 1 }) : ({})
    // FreeType's own rasteriser: weights read true and small sizes stay crisp at scale 1.
    renderType: Text.NativeRendering
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
}
