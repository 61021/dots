import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components

// The controller's Home menu (popup "padmenu", hold Back): the rare actions as big tiles, read from the
// couch. kw-pad-desktop sends the D-pad as arrows and A as Enter while it is open (it sees
// $XDG_RUNTIME_DIR/kw-padmenu); B or Back closes it. Keyboard and mouse work too.
PanelWindow {
    id: win

    readonly property bool want: Ui.popup === "padmenu"
    readonly property string marker: Quickshell.env("XDG_RUNTIME_DIR") + "/kw-padmenu"
    readonly property int columns: 3
    property int current: 0
    property bool mapped: false

    readonly property var tiles: [
        { icon: "game-controller", label: "Big Picture", act: "bigpicture" },
        { icon: "arrow-square-left", label: "Window left", act: "moveleft" },
        { icon: "arrow-square-right", label: "Window right", act: "moveright" },
        { icon: "x-square", label: "Close window", act: "close" },
        { icon: "monitor", label: "Display mode", act: "display" },
        { icon: "television-simple", label: "TV on HDMI 1", act: "tv" },
        { icon: "cursor", label: "Pointer on or off", act: "pointer" },
        { icon: "list-dashes", label: "Controls", act: "controls" },
        { icon: "power", label: "Power", act: "power" }
    ]

    function hypr(lua: string): void {
        Quickshell.execDetached(["hyprctl", "eval", lua]);
    }
    function run(act: string): void {
        // Power and Controls open another popup in place of this one; the rest close it first, so a window
        // action lands on the window under the menu.
        switch (act) {
        case "power": Ui.close(); Ui.open("qs", "power"); return;
        case "controls": Ui.close(); Ui.open("pad", ""); return;
        }
        Ui.close();
        switch (act) {
        case "bigpicture": hypr('hl.exec_cmd("steam steam://open/bigpicture")'); break;
        case "moveleft": hypr('hl.dispatch(hl.dsp.window.move({ workspace = "r-1" }))'); break;
        case "moveright": hypr('hl.dispatch(hl.dsp.window.move({ workspace = "r+1" }))'); break;
        case "close": hypr("hl.dispatch(hl.dsp.window.close())"); break;
        case "display": hypr('hl.exec_cmd("~/.config/hypr/scripts/display-mode.sh")'); break;
        case "tv": Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/kw-tv-hdmi"]); break;
        // kw-pad-desktop owns pointer control: USR1 flips it and it says which way in a toast.
        case "pointer": Quickshell.execDetached(["systemctl", "--user", "kill", "-s", "USR1", "kw-pad-desktop.service"]); break;
        }
    }
    function step(dx: int, dy: int): void {
        const n = tiles.length;
        const row = Math.floor(current / columns), col = current % columns;
        const rows = Math.ceil(n / columns);
        const r = (row + dy + rows) % rows, c = (col + dx + columns) % columns;
        current = Math.min(n - 1, r * columns + c);
    }

    onWantChanged: {
        mapped = want;
        if (want) {
            current = 0;
            Quickshell.execDetached(["touch", marker]);
            Qt.callLater(() => dim.forceActiveFocus());
        } else {
            Quickshell.execDetached(["rm", "-f", marker]);
        }
    }

    screen: Ui.screen
    visible: mapped
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "kw-padmenu"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: want ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Rectangle {
        id: dim
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.55)
        focus: true
        Keys.onPressed: event => {
            switch (event.key) {
            case Qt.Key_Left: win.step(-1, 0); break;
            case Qt.Key_Right: win.step(1, 0); break;
            case Qt.Key_Up: win.step(0, -1); break;
            case Qt.Key_Down: win.step(0, 1); break;
            case Qt.Key_Return: case Qt.Key_Enter: case Qt.Key_Space: win.run(win.tiles[win.current].act); break;
            case Qt.Key_Escape: Ui.close(); break;
            default: return;
            }
            event.accepted = true;
        }
        MouseArea {
            anchors.fill: parent
            onPressed: Ui.close()
        }

        Rectangle {
            id: card
            readonly property real k: win.screen ? Math.max(1, Math.min(win.screen.width / 1100, win.screen.height / 720)) : 1
            readonly property real tile: 150 * k
            readonly property real gap: 14 * k
            anchors.centerIn: parent
            width: grid.width + 2 * 28 * k
            height: grid.height + 2 * 28 * k
            radius: 28 * k
            color: Theme.bg0
            border.width: 1
            border.color: Theme.edge

            MouseArea { anchors.fill: parent }  // a click on the card itself doesn't close it

            Grid {
                id: grid
                anchors.centerIn: parent
                columns: win.columns
                spacing: card.gap

                Repeater {
                    model: win.tiles

                    Rectangle {
                        id: tile
                        required property var modelData
                        required property int index
                        readonly property bool selected: win.current === index

                        width: card.tile
                        height: card.tile
                        radius: 18 * card.k
                        color: selected ? Theme.fgHi : Theme.bg1

                        Column {
                            anchors.centerIn: parent
                            width: parent.width - 20 * card.k
                            spacing: 12 * card.k
                            Image {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 44 * card.k
                                height: width
                                sourceSize: Qt.size(width * 2, height * 2)
                                source: Theme.icon("pad-" + tile.modelData.icon + (tile.selected ? "-dark" : ""))
                            }
                            T {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideNone
                                text: tile.modelData.label
                                color: tile.selected ? Theme.bg0 : Theme.fg0
                                font.pixelSize: 15 * card.k
                                font.styleName: "Medium"
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: win.current = tile.index
                            onClicked: win.run(tile.modelData.act)
                        }
                    }
                }
            }
        }
    }
}
