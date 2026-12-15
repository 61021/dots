import QtQuick
import qs
import qs.components
import qs.services

// GNOME's system menu button: every status icon in one pill that opens Quick
// settings (lit while open). Scroll changes the volume, middle-click mutes,
// right-click opens the mixer. Glyphs keep their values in tooltips.
Btn {
    id: root

    implicitWidth: row.implicitWidth + 26
    implicitHeight: 37
    radius: 12
    base: Qt.rgba(1, 1, 1, 0.04)
    hoverTint: Qt.rgba(1, 1, 1, 0.04)
    pressTint: Qt.rgba(1, 1, 1, 0.09)
    lit: Ui.popup === "qs"
    wheelEnabled: true
    onClicked: Ui.toggle("qs")
    onMiddleClicked: Audio.toggleMute()
    onRightClicked: Audio.mixer()
    onWheel: steps => Audio.step(steps * 0.05)

    function tint(level: string): color {
        return level === "charging" ? Theme.success : level === "critical" ? Theme.error : level === "low" ? Theme.warning : Theme.fg0;
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 13

        // Every connected Bluetooth device and external drive.
        Row {
            spacing: 11
            visible: Bt.d.devs.length + Sys.drives.length > 0
            Repeater {
                model: Bt.d.devs
                Item {
                    id: dev
                    required property var modelData
                    implicitWidth: pair.implicitWidth
                    implicitHeight: pair.implicitHeight
                    Row {
                        id: pair
                        spacing: 6
                        Icon { name: "bt-" + dev.modelData.icon; size: Theme.barIcon; anchors.verticalCenter: parent.verticalCenter }
                        T {
                            visible: dev.modelData.bat >= 0
                            text: dev.modelData.bat + "%"
                            color: root.tint(dev.modelData.state)
                            font.pixelSize: Theme.barText
                            font.styleName: "Medium"
                            font.letterSpacing: 0.2
                            tnum: true
                        }
                    }
                    Tip { text: dev.modelData.bat >= 0 ? dev.modelData.name + ", " + dev.modelData.bat + "%" : dev.modelData.name; block: root.pressed || root.lit }
                }
            }
            Repeater {
                model: Sys.drives
                Icon {
                    required property var modelData
                    name: "hard-drive"
                    size: Theme.barIcon
                    Tip { text: modelData.name + ", " + modelData.sub; block: root.pressed || root.lit }
                }
            }
        }
        Icon {
            path: Net.d.icon
            size: Theme.barIcon
            Tip { text: Net.d.tip; block: root.pressed || root.lit }
        }
        Icon {
            name: Audio.icon
            size: Theme.barIcon
            Tip { text: Audio.muted ? "Muted" : "Volume " + Audio.percent + "%"; block: root.pressed || root.lit }
        }
        Row {
            spacing: 6
            Icon { name: Power.icon; size: Theme.barIcon; anchors.verticalCenter: parent.verticalCenter }
            T {
                text: Power.label
                color: root.tint(Power.level)
                font.pixelSize: Theme.barText
                font.styleName: "Medium"
                font.letterSpacing: 0.2
                tnum: true
                Behavior on color { ColorAnimation { duration: Theme.fast } }
            }
        }
    }
}
