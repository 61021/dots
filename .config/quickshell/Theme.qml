pragma Singleton

import QtQuick
import Quickshell

// Palette and motion tokens (~/stuff/constants/colors/palette.md).
Singleton {
    readonly property color bg0: "#000000"
    readonly property color bg1: "#171717"
    readonly property color bg2: "#262626"
    readonly property color fg0: "#e5e5e5"
    readonly property color fg1: "#a1a1a1"
    readonly property color fgHi: "#fafafa"
    readonly property color borderSoft: Qt.rgba(1, 1, 1, 0.08)
    // The resting edge of the controls on the Quick settings card.
    readonly property color edge: Qt.rgba(1, 1, 1, 0.12)
    readonly property color borderHard: Qt.rgba(1, 1, 1, 0.2)
    readonly property color accent: "#fafafa"
    readonly property color success: "#00d492"
    readonly property color warning: "#ffd230"
    readonly property color error: "#ff6467"
    readonly property color info: "#51a2ff"

    readonly property string font: "IBM Plex Sans"

    // Hover and small state fades: seen tens of times a day, so kept at 150.
    readonly property int fast: 150
    readonly property int menuIn: 140
    readonly property int menuOut: 110
    readonly property int expand: 220
    // A Quick settings menu growing out of its button, and shrinking back.
    readonly property int morphIn: 320
    readonly property int morphOut: 200
    // cubic-bezier(0.23, 1, 0.32, 1): quick start, long settle.
    readonly property list<real> out: [0.23, 1, 0.32, 1, 1, 1]
    // cubic-bezier(0.4, 0, 0.2, 1)
    readonly property list<real> inOut: [0.4, 0, 0.2, 1, 1, 1]

    // cubic-bezier(0.32, 0.72, 0, 1): iOS's sheet curve.
    readonly property list<real> morph: [0.32, 0.72, 0, 1, 1, 1]

    function mix(a: real, b: real, t: real): real {
        return a + (b - a) * t;
    }
    // Weighted by alpha, so a faint tint fading into a solid colour never flashes bright on the way.
    function mixColor(a: color, b: color, t: real): color {
        const o = mix(a.a, b.a, t);
        if (o === 0) return Qt.rgba(b.r, b.g, b.b, 0);
        return Qt.rgba(mix(a.r * a.a, b.r * b.a, t) / o, mix(a.g * a.a, b.g * b.a, t) / o, mix(a.b * a.a, b.b * b.a, t) / o, o);
    }
    function alpha(c: color, a: real): color {
        return Qt.rgba(c.r, c.g, c.b, a);
    }
    function icon(name: string): string {
        return name === "" ? "" : Quickshell.shellDir + "/icons/" + name + ".svg";
    }
    function script(name: string): string {
        return Quickshell.shellDir + "/scripts/" + name;
    }
}
