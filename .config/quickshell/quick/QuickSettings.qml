import QtQuick
import Quickshell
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
    readonly property real fixed: 24 + top.height + 10 + 4 * 52 + 3 * 8 + 10 + 40 + (hasPanel ? 48 : 0) + drives.implicitHeight
    // The brightness bar drives the laptop panel; docked with the lid's screen
    // off there is nothing for it to move.
    readonly property bool hasPanel: Quickshell.screens.some(s => s.name.startsWith("eDP"))
    readonly property real listRoom: Math.max(160, room - fixed - 12)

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
                anchors.right: power.left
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
                anchors.right: power.left
                height: parent.height
                text: Power.health > 0 ? "Battery health " + Power.health + "%" : ""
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
                border.color: open ? Qt.rgba(1, 1, 1, 0.22) : hovered ? Qt.rgba(1, 1, 1, 0.14) : Theme.borderSoft
                tip: "Lock, suspend, restart or power off"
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

        Item { width: 1; height: 10 }
        Row {
            width: parent.width
            spacing: 8
            Toggle {
                width: (parent.width - 8) / 2
                icon: "qs-wifi"
                title: "Wi-Fi"
                menu: "wifi"
                on: Net.radio
                busy: Net.connecting
                sub: !Net.radio ? "Off" : Net.connecting ? "Connecting…" : Net.d.conn.ssid !== "" ? Net.d.conn.ssid : "Not connected"
                onClicked: Net.setRadio(!Net.radio)
            }
            Toggle {
                width: (parent.width - 8) / 2
                icon: "bt-bluetooth"
                title: "Bluetooth"
                menu: "bt"
                on: Bt.d.on
                busy: Bt.d.busy !== ""
                sub: Bt.d.busy !== "" ? Bt.d.act : !Bt.d.on ? "Off" : Bt.d.summary !== "" ? Bt.d.summary : "On"
                onClicked: Bt.power(!Bt.d.on)
            }
        }
        Collapsible {
            open: Ui.view === "wifi"
            WifiMenu { cap: root.listRoom - 136 }
        }
        Collapsible {
            open: Ui.view === "bt"
            BtMenu { cap: root.listRoom - 80 }
        }

        Item { width: 1; height: 8 }
        Row {
            width: parent.width
            spacing: 8
            Toggle {
                width: (parent.width - 8) / 2
                icon: Power.profile === "performance" ? "qs-lightning" : Power.profile === "power-saver" ? "qs-leaf" : "qs-scales"
                title: "Power mode"
                menu: "profile"
                on: Power.profile !== "balanced"
                sub: Power.profile === "performance" ? "Performance" : Power.profile === "power-saver" ? "Power saver" : "Balanced"
                onClicked: Ui.setView("profile")
            }
            Toggle {
                width: (parent.width - 8) / 2
                icon: "moon"
                title: "Eye comfort"
                menu: "eye"
                on: Vars.eye.state === "connected"
                sub: Vars.eye.state === "connected" ? (Vars.eye.detail || "On") : "Off"
                onClicked: Sys.toggleEye()
            }
        }
        Collapsible {
            open: Ui.view === "profile"
            ProfileMenu {}
        }
        Collapsible {
            open: Ui.view === "eye"
            EyeMenu {}
        }

        Item { width: 1; height: 8 }
        Row {
            width: parent.width
            spacing: 8
            Toggle {
                width: (parent.width - 8) / 2
                icon: "shield-check"
                title: "VPN"
                menu: "vpn"
                on: Net.vpnOn
                busy: Net.vpnState === "connecting" || Net.vpnState === "disconnecting"
                sub: Net.vpnState === "connecting" ? "Connecting…" : Net.vpnState === "disconnecting" ? "Disconnecting…" : Net.d.vpn.state === "connected" ? (Net.d.vpn.name || "On") : "Off"
                onClicked: Net.vpnClick()
                onRightClicked: Net.vpnSettings()
            }
            Toggle {
                width: (parent.width - 8) / 2
                icon: "cloud-check"
                title: "WARP"
                on: Sys.warp === "connected"
                busy: Sys.warp === "connecting" || Sys.warp === "disconnecting"
                sub: Sys.warp === "connecting" ? "Connecting…" : Sys.warp === "disconnecting" ? "Disconnecting…" : Sys.warp === "connected" ? "On" : "Off"
                onClicked: Sys.toggleWarp()
            }
        }
        Collapsible {
            open: Ui.view === "vpn"
            VpnMenu {}
        }

        Item { width: 1; height: 8 }
        Row {
            width: parent.width
            spacing: 8
            Toggle {
                width: (parent.width - 8) / 2
                icon: "gauge"
                title: "Data saver"
                on: Net.meteredWant === "" && Net.d.metered.on
                busy: Net.meteredWant !== ""
                sub: Net.meteredWant === "yes" ? "Turning on…" : Net.meteredWant === "no" ? "Turning off…" : Net.d.metered.on ? "On" : "Off"
                onClicked: Net.toggleMetered()
            }
            Toggle {
                width: (parent.width - 8) / 2
                icon: "monitor"
                title: "TV mode"
                on: Vars.tv.state === "connected"
                sub: Vars.tv.state === "connected" ? "On" : "Off"
                onClicked: Sys.toggleTv()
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
            open: root.hasPanel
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
}
