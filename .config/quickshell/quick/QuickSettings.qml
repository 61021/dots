import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.components
import qs.services

// Quick settings, the GNOME-style system menu under the bar's status button:
// battery and power on top, a grid of toggles, volume and brightness, drives.
// A toggle's menu slides out of it, joined to it, and the rest steps back.
PopCard {
    id: root

    property real room: 800   // height this screen gives the card

    // What the card takes with every menu folded, so the Wi-Fi and Bluetooth
    // lists know how tall they may grow before they scroll.
    readonly property int rows: Math.max(1, Math.ceil(visibleTiles.length / 2))
    readonly property real tileH: 52
    readonly property real fixed: 24 + top.height + 10 + rows * tileH + (rows - 1) * 8 + 10 + 40 + (Vars.canDim ? 48 : 0) + drives.implicitHeight
    readonly property real listRoom: Math.max(160, room - fixed - 12)

    readonly property var all: ["wifi", "bt", "profile", "eye", "vpn", "warp", "metered", "tv"].concat(Object.keys(Center.extras))
    readonly property var menus: ({ wifi: "wifi", bt: "bt", profile: "profile", eye: "eye", vpn: "vpn" })
    readonly property var visibleTiles: {
        const seen = [];
        for (const t of layout.tiles) if (all.includes(t) && !seen.includes(t)) seen.push(t);
        return seen;
    }
    readonly property var hidden: all.filter(t => !visibleTiles.includes(t))
    property bool editing: false
    // Dragging: the tile in hand and the place it would land; the grid shows `order`, the drop previewed.
    property string dragId: ""
    property int dropAt: -1
    readonly property var order: {
        if (dragId === "" || dropAt < 0) return visibleTiles;
        const t = visibleTiles.filter(x => x !== dragId);
        t.splice(Math.min(dropAt, t.length), 0, dragId);
        return t;
    }
    readonly property real tileW: (col.width - 8) / 2

    function setTiles(t: var): void { layout.tiles = t; }
    function hide(id: string): void { if (visibleTiles.length > 1) setTiles(visibleTiles.filter(t => t !== id)); }
    function show(id: string): void { setTiles(visibleTiles.concat([id])); }
    function tileComp(id: string): Component {
        return ({ wifi: wifiTile, bt: btTile, profile: profileTile, eye: eyeTile, vpn: vpnTile,
                  warp: warpTile, metered: meteredTile, tv: tvTile })[id] ?? extraTile;
    }
    function menuComp(id: string): Component {
        return ({ wifi: wifiMenu, bt: btMenu, profile: profileMenu, eye: eyeMenu, vpn: vpnMenu })[id] ?? extraMenu;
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
            if (Ui.popup === "qs") {
                scroll.contentY = 0;
                if (Ui.view === "edit") { root.editing = true; Ui.view = ""; }
            }
            if (Ui.popup !== "qs") {
                root.editing = false;
                root.dragId = "";
            }
        }
    }

    width: 398
    height: Math.min(room - 8, col.implicitHeight + 24)

    Flickable {
        id: scroll
        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: col.implicitHeight + 24
        boundsBehavior: Flickable.StopAtBounds
        onContentHeightChanged: if (contentY > Math.max(0, contentHeight - height)) contentY = Math.max(0, contentHeight - height)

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

            Item {
                id: batIcon
                x: 6
                anchors.verticalCenter: parent.verticalCenter
                width: Power.present ? gauge.width : 18
                height: 18
                Battery { id: gauge; visible: Power.present; anchors.verticalCenter: parent.verticalCenter }
                Icon { visible: !Power.present; name: Power.icon; size: 18 }
            }
            Column {
                anchors.left: batIcon.right
                anchors.leftMargin: 10
                anchors.right: root.editing ? edit.left : settings.left
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                T {
                    text: Power.label
                    color: Theme.fgHi
                    font.pixelSize: 14
                    font.styleName: "SemiBold"
                    tnum: true
                }
                T {
                    width: parent.width
                    text: Power.time || Power.status
                    font.pixelSize: 11
                    color: Theme.fg1
                }
            }
            Btn {
                id: battery
                anchors.left: parent.left
                anchors.right: root.editing ? edit.left : settings.left
                height: parent.height
                enabled: !root.editing
                tip: "Battery and charging"
                onClicked: Ui.setView("battery")
            }
            Btn {
                id: settings
                visible: !root.editing
                anchors.right: power.left
                anchors.rightMargin: 8
                width: 38; height: 38; radius: 12
                tip: "Settings · Super+I"
                onClicked: Center.open(Center.page)
                Icon { anchors.centerIn: parent; name: "gear-six"; size: 17 }
            }
            Btn {
                id: edit
                // Editing starts with a long press on any tile; this is the way out (his ask 2026-12-20:
                // an edit button always showing "is too much").
                visible: root.editing
                anchors.right: power.left
                anchors.rightMargin: 8
                width: 38
                height: 38
                radius: 12
                base: hovered ? Theme.bg2 : Theme.bg1
                hoverTint: "transparent"
                pressTint: Qt.rgba(1, 1, 1, 0.05)
                border.width: 1
                border.color: hovered ? Qt.rgba(1, 1, 1, 0.22) : Theme.edge
                tip: "Done"
                onClicked: root.editing = false
                Behavior on color { ColorAnimation { duration: Theme.fast } }
                Behavior on border.color { ColorAnimation { duration: Theme.fast } }
                Icon { anchors.centerIn: parent; name: "check"; size: 16 }
            }
            Btn {
                id: power
                anchors.right: parent.right
                width: 38
                height: 38
                radius: 12
                readonly property bool open: Ui.view === "power"
                readonly property bool joined: powerPanel.joined > 0   // the panel draws its ground
                base: joined ? "transparent" : open || hovered ? Theme.bg2 : Theme.bg1
                hoverTint: "transparent"
                pressTint: joined ? "transparent" : Qt.rgba(1, 1, 1, 0.05)
                border.width: joined ? 0 : 1
                border.color: open ? Qt.rgba(1, 1, 1, 0.22) : hovered ? Qt.rgba(1, 1, 1, 0.14) : Theme.edge
                lit: open
                onClicked: Ui.setView("power")
                Behavior on color { ColorAnimation { duration: Theme.fast } }
                Behavior on border.color { ColorAnimation { duration: Theme.fast } }
                Icon { anchors.centerIn: parent; name: "power"; size: 16 }
            }
        }
        Drawer {
            id: powerPanel
            open: Ui.view === "power"
            from: power
            fromFill: Theme.bg2
            fromRadius: power.radius
            gap: 10
            PowerMenu { bare: true }
        }
        Drawer {
            id: batteryPanel
            from: battery
            fromRadius: battery.radius
            open: Ui.view === "battery"
            Loader { width: parent.width; active: batteryPanel.open || batteryPanel.progress > 0; sourceComponent: CenterPage { bare: true; page: "battery" } }
        }

        // The toggles, two to a row, each row's menus sliding out under it.
        Item { id: gridStart; width: 1; height: 10 }
        Repeater {
            model: root.rows
            delegate: Column {
                id: rowBox
                required property int index
                readonly property var ids: root.order.slice(index * 2, index * 2 + 2)
                width: col.width
                topPadding: index > 0 ? 8 : 0
                Row {
                    width: parent.width
                    spacing: 8
                    Repeater {
                        id: slots
                        model: rowBox.ids
                        delegate: TileSlot {
                            required property string modelData
                            tile: modelData
                            height: root.tileH
                            width: root.tileW
                            sourceComponent: root.tileComp(modelData)
                            editing: root.editing
                            ghosted: root.dragId === modelData
                            onHeld: {
                                Ui.view = "";
                                root.editing = true;
                            }
                        }
                    }
                }
                // Both menus of a row share one place, so one can leave as the other arrives.
                Item {
                    width: parent.width
                    height: childrenRect.height
                    z: -1
                    Repeater {
                        model: rowBox.ids
                        delegate: Drawer {
                            z: open ? 1 : 0
                            id: menuBox
                            required property string modelData
                            required property int index
                            readonly property TileSlot slot: slots.count > index ? slots.itemAt(index) : null
                            from: slot
                            fromFill: slot?.toggle?.solid ?? Theme.bg1
                            line: slot?.toggle?.line ?? Theme.edge
                            Binding { target: menuBox.slot?.toggle ?? null; property: "joined"; value: menuBox.joined; when: !!menuBox.slot?.toggle }
                            readonly property string menu: root.menus[modelData] ?? (Center.extras[modelData] ? modelData : "")
                            open: !root.editing && menu !== "" && Ui.view === menu
                            onProgressChanged: if (open && progress === 1) {
                                const start = mapToItem(scroll.contentItem, 0, 0).y - root.tileH;
                                scroll.contentY = Math.max(0, Math.min(start, Math.max(scroll.contentY, start + height + root.tileH + 8 - scroll.height)));
                            }
                            Loader {
                                readonly property string tileId: menuBox.modelData
                                width: menuBox.width
                                active: !!root.menus[menuBox.modelData] || menuBox.open || menuBox.progress > 0
                                sourceComponent: root.menuComp(menuBox.modelData)
                            }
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
                            height: root.tileH
                            width: root.tileW
                            sourceComponent: root.tileComp(modelData)
                            editing: true
                            spare: true
                            onTapped: root.show(modelData)
                        }
                    }
                }
                T {
                    x: 4
                    width: parent.width - 8
                    wrapMode: Text.WordWrap
                    text: "Drag tiles to move them. Changes save as you go."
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
                iconTappable: true
                onIconClicked: Audio.toggleMute()
                label: ""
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
                readonly property bool joined: audioPanel.joined > 0
                border.width: joined ? 0 : 1
                border.color: open ? Qt.rgba(1, 1, 1, 0.28) : Theme.edge
                hoverTint: Qt.rgba(1, 1, 1, 0.05)
                pressTint: joined ? "transparent" : Qt.rgba(1, 1, 1, 0.1)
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
        Drawer {
            id: audioPanel
            open: Ui.view === "audio"
            from: outputs
            AudioMenu { bare: true }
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
        Collapsible {
            open: !root.editing && !!Center.playing
            MenuCard {
                MenuRow { label: Center.gameLine; sub: [Center.thermal, Center.panel?.mode].filter(Boolean).join(" · "); submenu: true; onClicked: Ui.open("overlay", "") }
                MenuRow { label: Center.padLine }
            }
        }
        Collapsible {
            open: !root.editing && !!Center.external
            MenuCard {
                MenuRow { label: [Center.external?.name, Center.external?.mode].join(" · "); sub: [Center.external?.hdr, Center.currentAudio].join(" · ") }
            }
        }
        Collapsible {
            open: !root.editing && (Net.d.metered.on || !!Center.data.hotspot)
            MenuCard {
                MenuRow { icon: "cell-tower"; label: Center.usage; sub: !Center.data.pause ? Center.downloads : Center.data.pause === "Metered network" ? "Downloads paused" : "Downloads paused · " + Center.data.pause }
            }
        }
    }

    // Editing: one layer over the grid takes every press there. A press on a tile's minus badge hides it;
    // a press and drag lifts the tile, the others make room as it moves, and letting go drops it there.
    MouseArea {
        id: dragLayer
        readonly property real gridTop: col.y + gridStart.y + gridStart.height
        readonly property real rowPitch: root.tileH + 8
        preventStealing: true
        property point grabAt
        property point startAt
        property string lifting: ""
        visible: root.editing
        x: col.x - 8
        y: gridTop - 8
        width: col.width + 16
        height: root.rows * rowPitch + 8
        z: 10
        cursorShape: root.dragId !== "" ? Qt.ClosedHandCursor : Qt.OpenHandCursor

        // The grid place under a point of this layer, as an index into the tiles.
        function slotAt(px: real, py: real): int {
            const gx = px - 8, gy = py - 8;
            const r = Math.max(0, Math.min(root.rows - 1, Math.floor(gy / rowPitch)));
            const c = gx < root.tileW + 4 ? 0 : 1;
            return Math.min(root.visibleTiles.length - 1, r * 2 + c);
        }
        function slotPos(i: int): point { return Qt.point(8 + (i % 2) * (root.tileW + 8), 8 + Math.floor(i / 2) * rowPitch); }

        onPressed: mouse => {
            const i = slotAt(mouse.x, mouse.y);
            const p = slotPos(i);
            // The badge sits over the tile's gridTop right corner (TileSlot), 20 px, with some slack.
            if (mouse.x > p.x + root.tileW - 18 && mouse.x < p.x + root.tileW + 10 && mouse.y > p.y - 10 && mouse.y < p.y + 18) {
                root.hide(root.visibleTiles[i]);
                lifting = "";
                return;
            }
            lifting = root.visibleTiles[i] ?? "";
            startAt = Qt.point(mouse.x, mouse.y);
            grabAt = Qt.point(mouse.x - p.x, mouse.y - p.y);
        }
        onPositionChanged: mouse => {
            if (lifting === "") return;
            if (root.dragId === "" && Math.abs(mouse.x - startAt.x) + Math.abs(mouse.y - startAt.y) < 6) return;
            root.dragId = lifting;
            ghost.x = x + mouse.x - grabAt.x;
            ghost.y = y + mouse.y - grabAt.y;
            root.dropAt = slotAt(mouse.x - grabAt.x + root.tileW / 2, mouse.y - grabAt.y + root.tileH / 2);
        }
        onReleased: {
            if (root.dragId !== "") root.setTiles(root.order);
            root.dragId = "";
            root.dropAt = -1;
            lifting = "";
        }
        onCanceled: {
            root.dragId = "";
            root.dropAt = -1;
            lifting = "";
        }
    }
    Loader {
        id: ghost
        readonly property string tileId: root.dragId
        visible: root.dragId !== ""
        z: 11
        width: root.tileW
        height: root.tileH
        enabled: false
        scale: 1.03
        sourceComponent: root.dragId !== "" ? root.tileComp(root.dragId) : null
    }
    }

    Rectangle {
        visible: scroll.contentHeight > scroll.height + 1
        anchors.right: parent.right
        anchors.rightMargin: 3
        y: 12 + scroll.visibleArea.yPosition * (scroll.height - 24)
        width: 3
        height: (scroll.height - 24) * scroll.visibleArea.heightRatio
        radius: 2
        color: Theme.borderHard
    }

    Component { id: extraTile; ExtraTile { tileId: parent?.tileId ?? "" } }
    Component { id: extraMenu; CenterPage { bare: true; page: parent?.tileId ?? "" } }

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
            accent: Power.profile === "performance" ? Theme.warning : Theme.success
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
            icon: "warp"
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
            sub: Net.meteredWant === "yes" ? "Turning on…" : Net.meteredWant === "no" ? "Turning off…" : Net.d.metered.on ? "Metered" : "Off"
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
    Component { id: wifiMenu; WifiMenu { bare: true; cap: root.listRoom - 136 } }
    Component { id: btMenu; BtMenu { bare: true; cap: root.listRoom - 80 } }
    Component { id: profileMenu; ProfileMenu { bare: true } }
    Component { id: eyeMenu; EyeMenu { bare: true } }
    Component { id: vpnMenu; VpnMenu { bare: true } }
}
