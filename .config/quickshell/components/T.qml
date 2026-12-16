import QtQuick
import qs

Text {
    property bool tnum: false

    // Weights go by style name ("Medium", "SemiBold", "Bold"): Qt can file every
    // face of a family under weight 400 (IBM Plex Sans did), so font.weight may miss.
    color: Theme.fg0
    font.family: Theme.font
    font.pixelSize: 13
    font.features: tnum ? ({ "tnum": 1 }) : ({})
    // FreeType's own rasteriser: weights read true and small sizes stay crisp at scale 1.
    renderType: Text.NativeRendering
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
}
