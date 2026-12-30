import QtQuick
import qs
import qs.components
import qs.services

Column {
    id: root
    width: parent ? parent.width : 0
    spacing: 26
    readonly property var d: Prefs.data.mouse ?? ({})
    function set(key: string, value: var): void { Prefs.hypr("mouse", key, value); }
    SGroup {
        title: "Mouse and touchpad"
        SliderRow {
            label: "Pointer speed"
            steps: 20
            level: ((root.d.mouseSpeed ?? 0) + 1) / 2
            say: v => { const n = Math.round((v * 2 - 1) * 10); return n === 0 ? "Normal" : (n > 0 ? "+" : "\u2212") + Math.abs(n); }
            onSettled: v => root.set("mouseSpeed", Math.round((v * 2 - 1) * 10) / 10)
        }
        SwitchRow { label: "Speed up with movement"; sub: "The faster you move, the further the pointer goes"; on: root.d.accel !== "flat"; onToggled: root.set("accel", on ? "flat" : "adaptive") }
        SRow {
            label: "Main button"
            Segments {
                anchors.verticalCenter: parent.verticalCenter
                options: [{ id: false, name: "Left" }, { id: true, name: "Right" }]
                current: root.d.leftHanded
                onChosen: v => root.set("leftHanded", v)
            }
        }
    }
    SGroup {
        title: "Mouse"
        SwitchRow { label: "Natural scrolling"; sub: "The page follows the wheel, like a phone"; on: root.d.mouseNatural === true; onToggled: root.set("mouseNatural", !on) }
    }
    SGroup {
        title: "Touchpad"
        SwitchRow { label: "Natural scrolling"; sub: "The page follows your fingers, like a phone"; on: root.d.natural === true; onToggled: root.set("natural", !on) }
        SwitchRow { label: "Tap to click"; on: root.d.tap === true; onToggled: root.set("tap", !on) }
        SwitchRow { label: "Ignore while typing"; sub: "Off keeps it working in games that use both hands"; on: root.d.typing === true; onToggled: root.set("typing", !on) }
        SliderRow {
            label: "Scroll speed"
            steps: 18
            level: ((root.d.scroll ?? 1) - 0.2) / 1.8
            say: v => Math.round((0.2 + v * 1.8) * 100) + "%"
            onSettled: v => root.set("scroll", Math.round((0.2 + v * 1.8) * 10) / 10)
        }
    }
}
