import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// The controller's Home menu (popup "padmenu", hold Back): the rare actions as big tiles, read from the
// couch. kw-pad-desktop sends the D-pad as arrows and A as Enter while it is open (it sees
// $XDG_RUNTIME_DIR/kw-padmenu); B or Back closes it. Keyboard and mouse work too.
PanelWindow {
    id: win

    readonly property bool overlay: Ui.popup === "overlay"
    readonly property bool want: Ui.popup === "padmenu" || overlay
    readonly property var game: Center.playing
    readonly property var external: Center.external
    readonly property var tiers: ["light", "standard", "aaa"]
    readonly property var limits: ["0", "30", "60", "90", "120"]
    onOverlayChanged: current = 0
    readonly property string marker: Quickshell.env("XDG_RUNTIME_DIR") + "/kw-padmenu"
    readonly property int columns: 3
    property int current: 0
    property bool mapped: false

    readonly property var tiles: overlay ? [
        { icon: "game-controller", label: game ? "Profile · " + game.tier.toUpperCase() : "Game profiles", act: "tier" },
        { icon: "list-dashes", label: game && game.fps !== "0" ? game.fps + " FPS" : "FPS · Unlimited", act: "fps" },
        { icon: "monitor", label: game?.hud ? "MangoHud on" : "MangoHud off", act: "hud" },
        { icon: "list-dashes", label: Notifs.paused ? "Resume alerts" : "Pause alerts", act: "quiet" },
        { icon: "arrow-square-right", label: Center.currentAudio, act: "sound" },
        { icon: "monitor", label: external ? "Cycle displays" : "Laptop display", act: "screens" },
        { icon: "television-simple", label: external?.enabled ? "HDR · " + (external.hdr === "hdr" ? "On" : "Off") : "No external HDR", act: "hdr" },
        { icon: "cursor", label: Center.data.takeover ? "Back to the game" : "Use the desktop", act: "takeover" },
        { icon: "monitor", label: "Screenshot", act: "shot" },
        { icon: "game-controller", label: "Home menu", act: "home" },
        { icon: "list-dashes", label: Center.data.recording ? "Stop recording" : "Record…", act: "record" },
        { icon: "x-square", label: "Dismiss", act: "dismiss" }
    ] : [
        { icon: "game-controller", label: "Big Picture", act: "bigpicture" },
        { icon: "arrow-square-left", label: "Window left", act: "moveleft" },
        { icon: "arrow-square-right", label: "Window right", act: "moveright" },
        { icon: "x-square", label: "Close window", act: "close" },
        { icon: "monitor", label: "Display mode", act: "display" },
        { icon: "television-simple", label: "TV on HDMI 1", act: "tv" },
        { icon: "cursor", label: "Pointer on or off", act: "pointer" },
        { icon: "list-dashes", label: "Controls", act: "controls" },
        { icon: "power", label: "Power", act: "power" },
        { icon: "game-controller", label: "Game overlay", act: "overlay" },
        { icon: "monitor", label: "Screenshot", act: "shot" },
        { icon: "list-dashes", label: "Quick settings", act: "quick" }
    ]

    function hypr(lua: string): void {
        Quickshell.execDetached(["hyprctl", "eval", lua]);
    }
    function run(act: string): void {
        // Power and Controls open another popup in place of this one; the rest close it first, so a window
        // action lands on the window under the menu.
        switch (act) {
        case "overlay": Ui.open("overlay", ""); return;
        case "home": Ui.open("padmenu", ""); return;
        case "quick": Ui.open("qs", ""); return;
        case "tier": case "fps": case "hud": {
            if (!game) { Center.open("game"); return; }
            const next = act === "tier" ? tiers[(tiers.indexOf(game.tier) + 1) % tiers.length] : act === "fps" ? limits[(limits.indexOf(game.fps) + 1) % limits.length] : !game.hud;
            Center.saveGame(game, act, next);
            return;
        }
        case "quiet":
            if (!Notifs.paused && game) Notifs.pauseUntil(-2);
            else Notifs.togglePaused();
            return;
        case "sound": {
            const sinks = Audio.sinks;
            if (sinks.length) Center.route(sinks[(sinks.findIndex(item => item.active) + 1) % sinks.length].name);
            return;
        }
        case "screens": if (external) run("display"); else Center.open("display"); return;
        case "hdr": if (external?.enabled) Center.act("mode", external.name, external.hdr === "hdr" ? "srgb" : "hdr"); return;
        case "shot": Center.capture("output"); return;
        case "record": Center.act("record", Center.data.recording ? "stop" : "start"); Ui.close(); return;
        case "pointer": Center.pointer(); return;
        case "takeover": Center.takeover(); return;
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
            readonly property real k: win.screen ? Math.min(win.screen.width / 720, win.screen.height / 740, 1.6) : 1
            readonly property real tile: 176 * k
            readonly property real gap: 14 * k
            anchors.centerIn: parent
            width: grid.width + 2 * 28 * k
            height: grid.height + (win.overlay ? 158 : 56) * k
            radius: 28 * k
            color: Theme.bg0
            border.width: 1
            border.color: Theme.edge

            MouseArea { anchors.fill: parent }  // a click on the card itself doesn't close it

            Column {
                visible: win.overlay
                x: 28 * card.k; y: 21 * card.k; width: grid.width
                spacing: 5 * card.k
                T { width: parent.width; text: win.game ? Center.gameLine : "Game overlay  ·  " + Center.profile; font.styleName: "SemiBold"; font.pixelSize: 19 * card.k }
                T { width: parent.width; text: Center.padLine + "  ·  " + (Center.external?.enabled ? Center.external.mode : Center.panel?.mode || ""); color: Theme.fg1; font.pixelSize: 13 * card.k }
                T { width: parent.width; text: Center.feedback || (win.game ? "FPS and MangoHud: relaunch with kw gaming run %command%" : "Start a Steam game to adjust its profile here"); color: Center.failed && Center.feedback ? Theme.error : Theme.info; font.pixelSize: 13 * card.k }
            }
            Grid {
                id: grid
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 28 * card.k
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
                        height: 124 * card.k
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
