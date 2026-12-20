import QtQuick
import qs
import qs.components
import qs.services

PopCard {
    id: root
    width: Math.min(810, parent.width - 32)
    height: Math.min(676, parent.height - 32)
    color: Theme.bg0
    readonly property string page: Center.page
    onPageChanged: detail.contentY = 0
    onShownChanged: if (shown) detail.contentY = 0
    readonly property var icons: ["command", "sun", "list", "gauge", "bell", "monitor", "speaker-high", "battery-high", "bt-game-controller", "pad-cursor", "bt-device-mobile", "lightning", "hard-drive", "user"]

    T {
        x: 26; y: 23
        text: "KW Settings"
        font.pixelSize: 18
        font.styleName: "SemiBold"
        color: Theme.fgHi
    }
    Rectangle {
        x: 219; y: 18; width: 1; height: parent.height - 36
        color: Theme.edge
    }
    Scroller {
        x: 14; y: 65
        width: 192
        cap: root.height - 82
        Column {
            width: parent.width
            spacing: 3
            Repeater {
                model: Center.sections
                delegate: Btn {
                    id: tab
                    required property int index
                    required property string modelData
                    readonly property bool selected: modelData === root.page
                    width: parent.width
                    height: 38
                    radius: 10
                    base: selected ? Theme.alpha(Theme.success, 0.12) : "transparent"
                    onClicked: Center.page = modelData
                    Icon { x: 12; anchors.verticalCenter: parent.verticalCenter; name: root.icons[tab.index]; size: 16 }
                    T {
                        x: 40; anchors.verticalCenter: parent.verticalCenter
                        text: Center.names[tab.modelData]
                        color: tab.selected ? Theme.success : Theme.fg0
                        font.styleName: tab.selected ? "SemiBold" : "Regular"
                    }
                }
            }
        }
    }
    T {
        x: 244; y: 22
        text: Center.names[root.page] || "Settings"
        color: Theme.fgHi
        font.pixelSize: 20
        font.styleName: "SemiBold"
    }
    IconBtn {
        anchors.right: parent.right; anchors.rightMargin: 19; y: 19
        icon: "x"; tip: "Close · Esc"
        onClicked: Ui.close()
    }
    Scroller {
        id: detail
        x: 244; y: 65
        width: root.width - x - 18
        cap: root.height - 86
        Column {
            width: parent.width - 8
            spacing: 12
            Loader {
                active: root.shown && ["center", "appearance"].includes(root.page)
                visible: active
                width: parent.width
                sourceComponent: Row {
                    spacing: 8
                    enabled: false
                    Toggle { width: (parent.width - 8) / 2; height: Center.prefs.compact ? 44 : 52; icon: "qs-wifi"; title: "Wi-Fi"; sub: "Preview"; on: true }
                    Toggle { width: (parent.width - 8) / 2; height: Center.prefs.compact ? 44 : 52; icon: "bt-bluetooth"; title: "Bluetooth"; sub: "Preview" }
                }
            }
            Loader { width: parent.width; visible: active; active: root.shown && root.page === "audio"; sourceComponent: AudioMenu {} }
            Loader { width: parent.width; visible: active; active: root.shown; sourceComponent: CenterPage { page: root.page } }
        }
    }
}
