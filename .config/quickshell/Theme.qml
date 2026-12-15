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
    readonly property color borderHard: Qt.rgba(1, 1, 1, 0.2)
    readonly property color accent: "#fafafa"
    readonly property color success: "#00d492"
    readonly property color warning: "#ffd230"
    readonly property color error: "#ff6467"
    // The soft hairline as it reads over bg1 (an off toggle's edge).
    readonly property color edge: "#2a2a2a"

    readonly property string font: "IBM Plex Sans"
    // The bar's own scale; the menus keep 13px text and 16px icons.
    readonly property int barText: 14
    readonly property int barIcon: 17

    readonly property int fast: 180
    readonly property int menuIn: 140
    readonly property int menuOut: 110
    readonly property int expand: 220
    // cubic-bezier(0.23, 1, 0.32, 1): quick start, long settle.
    readonly property list<real> out: [0.23, 1, 0.32, 1, 1, 1]
    // cubic-bezier(0.4, 0, 0.2, 1)
    readonly property list<real> inOut: [0.4, 0, 0.2, 1, 1, 1]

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
