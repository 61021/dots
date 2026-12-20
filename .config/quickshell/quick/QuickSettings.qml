import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.components
import qs.services

// Quick settings, the GNOME-style system menu under the bar's status button:
// battery and power on top, a grid of toggles, volume and brightness, drives.
// A toggle's menu opens in place under its row and the rest steps back.
PopCard {
    id: root

    property real room: 800   // height this screen gives the card

    // What the card takes with every menu folded, so the Wi-Fi and Bluetooth
    // lists know how tall they may grow before they scroll.
    readonly property int rows: Math.max(1, Math.ceil(visibleTiles.length / 2))
    readonly property real fixed: 24 + top.height + 10 + rows * 52 + (rows - 1) * 8 + 10 + 40 + (Vars.canDim ? 48 : 0) + drives.implicitHeight
    readonly property real listRoom: Math.max(160, room - fixed - 12)

    // The toggle grid comes from quick-tiles.json (his ask 2026-12-20: "editable easily"): the pencil in
    // the header edits it in place, and the file can be edited by hand too; it reloads on save.
    readonly property var all: ["wifi", "bt", "profile", "eye", "vpn", "warp", "metered", "tv"]
    readonly property var menus: ({ wifi: "wifi", bt: "bt", profile: "profile", eye: "eye", vpn: "vpn" })
    readonly property var visibleTiles: {
        const seen = [];
        for (const t of layout.tiles) if (all.includes(t) && !seen.includes(t)) seen.push(t);
        return seen;
    }
    readonly property var hidden: all.filter(t => !visibleTiles.includes(t))
    property bool editing: false
    property string picked: ""

    function setTiles(t: var): void { layout.tiles = t; }
    function hide(id: string): void {
        if (picked === id) picked = "";
        setTiles(visibleTiles.filter(t => t !== id));
    }
    function show(id: string): void { setTiles(visibleTiles.concat([id])); }
    // Tap one tile, then another, and they swap places; tap the first again to let go.
    function pick(id: string): void {
        if (picked === "" || picked === id) {
            picked = picked === id ? "" : id;
            return;
        }
        const t = visibleTiles.slice();
        const a = t.indexOf(picked), b = t.indexOf(id);
        t[a] = id;
        t[b] = picked;
        picked = "";
        setTiles(t);
    }
    function tileComp(id: string): Component {
        return ({ wifi: wifiTile, bt: btTile, profile: profileTile, eye: eyeTile, vpn: vpnTile,
                  warp: warpTile, metered: meteredTile, tv: tvTile })[id] ?? null;
    }
    function menuComp(id: string): Component {
        return ({ wifi: wifiMenu, bt: btMenu, profile: profileMenu, eye: eyeMenu, vpn: vpnMenu })[id] ?? null;
    }

    FileView {
        path: Quickshell.shellDir + "/quick-tiles.json"
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        onLoadFailed: err => { if (err === FileViewError.FileNotFound) writeAdapter(); }
        JsonAdapter {
            id: layout
            property list<string> tiles: ["wifi", "bt", "profile", "eye", "vpn", "warp", "metered", "tv"]
        }
    }
    Connections {
        target: Ui
        function onPopupChanged(): void {
            if (Ui.popup !== "qs") {
                root.editing = false;
                root.picked = "";
            }
        }
    }

    width: 398
    height: col.implicitHeight + 24

    Column {
        id: col
        x: 12
        y: 12
        width: parent.width - 24

        // Battery, and the power button that opens the power menu.
        Item {
            id: top
            width: parent.width
            height: 38

            Icon {
                id: batIcon
                x: 6
                anchors.verticalCenter: parent.verticalCenter
                name: Power.icon
                size: 18
            }
            Column {
                anchors.left: batIcon.right
                anchors.leftMargin: 10
                anchors.right: edit.left
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                T {
                    text: Power.label
                    color: Power.charging ? Theme.success : Theme.fgHi
                    font.pixelSize: 14
                    font.styleName: "SemiBold"
                    tnum: true
                }
                T {
                    width: parent.width
                    text: Power.time !== "" ? Power.time : Power.status
                    font.pixelSize: 11
                    color: Theme.fg1
                }
            }
            Tip {
                anchors.fill: undefined
                anchors.left: parent.left
                anchors.right: edit.left
                height: parent.height
                text: Power.health > 0 ? "Battery health " + Power.health + "%" : ""
            }
            Btn {
                id: edit
                anchors.right: power.left
                anchors.rightMargin: 8
                width: 38
                height: 38
                radius: 12
                base: root.editing || hovered ? Theme.bg2 : Theme.bg1
                hoverTint: "transparent"
                pressTint: Qt.rgba(1, 1, 1, 0.05)
                border.width: 1
                border.color: root.editing ? Qt.rgba(1, 1, 1, 0.22) : hovered ? Qt.rgba(1, 1, 1, 0.14) : Theme.edge
                lit: root.editing
                tip: root.editing ? "Done" : "Edit tiles"
                onClicked: {
                    Ui.view = "";
                    root.picked = "";
                    root.editing = !root.editing;
                }
                Behavior on color { ColorAnimation { duration: Theme.fast } }
                Behavior on border.color { ColorAnimation { duration: Theme.fast } }
                Icon { anchors.centerIn: parent; name: root.editing ? "check" : "pencil-simple"; size: 16 }
            }
            Btn {
                id: power
                anchors.right: parent.right
                anchors.rightMargin: 2
                width: 38
                height: 38
                radius: 12
                readonly property bool open: Ui.view === "power"
                base: open || hovered ? Theme.bg2 : Theme.bg1
                hoverTint: "transparent"
                pressTint: Qt.rgba(1, 1, 1, 0.05)
                border.width: 1
                border.color: open ? Qt.rgba(1, 1, 1, 0.22) : hovered ? Qt.rgba(1, 1, 1, 0.14) : Theme.edge
                lit: open
                onClicked: Ui.setView("power")
                Behavior on color { ColorAnimation { duration: Theme.fast } }
                Behavior on border.color { ColorAnimation { duration: Theme.fast } }
                Icon { anchors.centerIn: parent; name: "power"; size: 16 }
            }
        }
        Collapsible {
            open: Ui.view === "power"
            gap: 10
            PowerMenu {}
        }

        // The toggles, two to a row, each row's menus unfolding under it.
        Item { width: 1; height: 10 }
        Repeater {
            model: root.rows
            delegate: Column {
                id: rowBox
                required property int index
                readonly property var ids: root.visibleTiles.slice(index * 2, index * 2 + 2)
                width: col.width
                topPadding: index > 0 ? 8 : 0
                Row {
                    width: parent.width
                    spacing: 8
                    Repeater {
                        model: rowBox.ids
                        delegate: TileSlot {
                            required property string modelData
                            tile: modelData
                            width: (col.width - 8) / 2
                            sourceComponent: root.tileComp(modelData)
                            editing: root.editing
                            selected: root.picked === modelData
                            onTapped: root.pick(modelData)
                            onBadge: root.hide(modelData)
                        }
                    }
                }
                Repeater {
                    model: rowBox.ids
                    delegate: Collapsible {
                        id: menuBox
                        required property string modelData
                        readonly property string menu: root.menus[modelData] ?? ""
                        open: !root.editing && menu !== "" && Ui.view === menu
                        Loader {
                            width: menuBox.width
                            active: menuBox.menu !== ""
                            sourceComponent: root.menuComp(menuBox.modelData)
                        }
                    }
                }
            }
        }

        // Edit mode: the tiles that are hidden, to add back.
        Collapsible {
            open: root.editing
            gap: 14
            Column {
                width: parent.width
                spacing: 8
                T {
                    x: 4
                    text: root.hidden.length ? "Hidden" : "Every tile is showing"
                    font.pixelSize: 11
                    color: Theme.fg1
                }
                Flow {
                    width: parent.width
                    spacing: 8
                    Repeater {
                        model: root.hidden
                        delegate: TileSlot {
                            required property string modelData
                            tile: modelData
                            width: (col.width - 8) / 2
                            sourceComponent: root.tileComp(modelData)
                            editing: true
                            spare: true
                            onTapped: root.show(modelData)
                            onBadge: root.show(modelData)
                        }
                    }
                }
                T {
                    x: 4
                    width: parent.width - 8
                    wrapMode: Text.WordWrap
                    text: "Tap two tiles to swap them. Changes save as you go."
                    font.pixelSize: 11
                    color: Theme.fg1
                }
            }
        }

        // Volume, with the arrow that opens the output menu under it.
        Item { width: 1; height: 10 }
        Dimmable {
            width: parent.width
            height: 40
            dimmed: Ui.view !== "" && Ui.view !== "audio"

            BigSlider {
                anchors.left: parent.left
                anchors.right: outputs.left
                anchors.rightMargin: 8
                icon: Audio.icon
                value: Math.min(1, Audio.volume)
                onMoved: v => Audio.setVolume(v)
                onDraggingChanged: Audio.holdTone(dragging, null)
            }
            Btn {
                id: outputs
                anchors.right: parent.right
                width: 40
                height: 40
                radius: 14
                readonly property bool open: Ui.view === "audio"
                border.width: 1
                border.color: open ? Qt.rgba(1, 1, 1, 0.28) : Theme.edge
                hoverTint: Qt.rgba(1, 1, 1, 0.05)
                tip: "Sound output"
                lit: open
                onClicked: Ui.setView("audio")
                Behavior on border.color { ColorAnimation { duration: Theme.fast } }
                Icon {
                    anchors.centerIn: parent
                    name: "caret-right"
                    size: 12
                    opacity: 0.75
                    rotation: outputs.open ? 90 : 0
                    Behavior on rotation {
                        NumberAnimation { duration: Theme.expand; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.out }
                    }
                }
            }
        }
        Collapsible {
            open: Ui.view === "audio"
            AudioMenu {}
        }

        Collapsible {
            // The laptop panel, or docked the monitors that take DDC/CI; with
            // neither there is nothing for the bar to move.
            open: Vars.canDim
            Dimmable {
                width: parent.width
                height: 40
                dimmed: Ui.view !== ""
                BigSlider {
                    anchors.fill: parent
                    icon: "sun"
                    from: 0.01
                    value: Vars.brightness / 100
                    onMoved: v => Sys.setBrightness(Math.max(1, Math.round(v * 100)))
                }
            }
        }

        Collapsible {
            id: drives
            open: Sys.drives.length > 0
            gap: 10
            Drives {}
        }
    }

    Component {
        id: wifiTile
        Toggle {
            icon: "qs-wifi"
            title: "Wi-Fi"
            menu: "wifi"
            on: Net.radio
            busy: Net.connecting
            sub: !Net.radio ? "Off" : Net.connecting ? "Connecting…" : Net.d.conn.ssid !== "" ? Net.d.conn.ssid : "Not connected"
            onClicked: Net.setRadio(!Net.radio)
        }
    }
    Component {
        id: btTile
        Toggle {
            icon: "bt-bluetooth"
            title: "Bluetooth"
            menu: "bt"
            on: Bt.d.on
            busy: Bt.d.busy !== ""
            sub: Bt.d.busy !== "" ? Bt.d.act : !Bt.d.on ? "Off" : Bt.d.summary !== "" ? Bt.d.summary : "On"
            onClicked: Bt.power(!Bt.d.on)
        }
    }
    Component {
        id: profileTile
        Toggle {
            icon: Power.profile === "performance" ? "qs-lightning" : Power.profile === "power-saver" ? "qs-leaf" : "qs-scales"
            title: "Power mode"
            menu: "profile"
            on: Power.profile !== "balanced"
            sub: Power.profile === "performance" ? "Performance" : Power.profile === "power-saver" ? "Power saver" : "Balanced"
            onClicked: Ui.setView("profile")
        }
    }
    Component {
        id: eyeTile
        Toggle {
            icon: "moon"
            title: "Eye comfort"
            menu: "eye"
            on: Vars.eye.state === "connected"
            sub: Vars.eye.state === "connected" ? (Vars.eye.detail || "On") : "Off"
            onClicked: Sys.toggleEye()
        }
    }
    Component {
        id: vpnTile
        Toggle {
            icon: "shield-check"
            title: "VPN"
            menu: "vpn"
            on: Net.vpnOn
            busy: Net.vpnState === "connecting" || Net.vpnState === "disconnecting"
            sub: Net.vpnState === "connecting" ? "Connecting…" : Net.vpnState === "disconnecting" ? "Disconnecting…" : Net.d.vpn.state === "connected" ? (Net.d.vpn.name || "On") : "Off"
            onClicked: Net.vpnClick()
            onRightClicked: Net.vpnSettings()
        }
    }
    Component {
        id: warpTile
        Toggle {
            icon: "cloud-check"
            title: "WARP"
            on: Sys.warp === "connected"
            busy: Sys.warp === "connecting" || Sys.warp === "disconnecting"
            sub: Sys.warp === "connecting" ? "Connecting…" : Sys.warp === "disconnecting" ? "Disconnecting…" : Sys.warp === "connected" ? "On" : "Off"
            onClicked: Sys.toggleWarp()
        }
    }
    Component {
        id: meteredTile
        Toggle {
            icon: "gauge"
            title: "Data saver"
            on: Net.meteredWant === "" && Net.d.metered.on
            busy: Net.meteredWant !== ""
            sub: Net.meteredWant === "yes" ? "Turning on…" : Net.meteredWant === "no" ? "Turning off…" : Net.d.metered.on ? "On" : "Off"
            onClicked: Net.toggleMetered()
        }
    }
    Component {
        id: tvTile
        Toggle {
            icon: "monitor"
            title: "TV mode"
            on: Vars.tv.state === "connected"
            sub: Vars.tv.state === "connected" ? "On" : "Off"
            onClicked: Sys.toggleTv()
        }
    }
    Component { id: wifiMenu; WifiMenu { cap: root.listRoom - 136 } }
    Component { id: btMenu; BtMenu { cap: root.listRoom - 80 } }
    Component { id: profileMenu; ProfileMenu {} }
    Component { id: eyeMenu; EyeMenu {} }
    Component { id: vpnMenu; VpnMenu {} }
}
