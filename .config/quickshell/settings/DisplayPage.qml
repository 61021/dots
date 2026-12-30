import QtQuick
import qs
import qs.components
import qs.services

Column {
    id: root
    width: parent ? parent.width : 0
    spacing: 26
    readonly property var screens: Prefs.data.display?.displays ?? []
    readonly property var panel: screens.find(s => s.panel) ?? null
    readonly property var outer: screens.find(s => !s.panel) ?? null
    readonly property var eye: Vars.eye
    function hz(rate: real): string { return String(Math.round(rate * 100) / 100) + " Hz"; }

    SGroup {
        visible: root.panel !== null && root.outer !== null && root.screens.length === 2
        title: "Arrangement"
        SRow {
            label: "Use " + (root.outer?.title ?? "")
            Segments {
                anchors.verticalCenter: parent.verticalCenter
                options: [{ id: "extend", name: "Extend" }, { id: "mirror", name: "Mirror" }, { id: "external", name: "Only this" }, { id: "laptop", name: "Laptop only" }]
                current: !root.outer?.enabled ? "laptop" : !root.panel?.enabled ? "external" : root.outer.mirror ? "mirror" : "extend"
                onChosen: id => Prefs.act("arrange", id)
            }
        }
    }
    Repeater {
        model: root.screens.filter(s => s.enabled)
        SGroup {
            id: screen
            required property var modelData
            readonly property string res: modelData.width + "x" + modelData.height
            readonly property var parsed: modelData.modes.map(m => ({ id: m, res: m.split("@")[0], rate: parseFloat(m.split("@")[1]) })).filter(m => parseInt(m.res) >= 1280)
            readonly property var rates: parsed.filter(m => m.res === res)
            readonly property var now: rates.find(m => Math.abs(m.rate - modelData.rate) < 0.05) ?? null
            function change(mode: string): void { Prefs.tryDisplay(["mode", modelData.name, mode], now ? ["mode", modelData.name, now.id] : null); }
            title: modelData.title
            ChoiceRow {
                label: "Resolution"
                options: Array.from(new Set(screen.parsed.map(m => m.res))).map(r => ({ id: r, name: r.replace("x", " × ") }))
                current: screen.res
                onChosen: res => screen.change(screen.parsed.filter(m => m.res === res).sort((a, b) => b.rate - a.rate)[0].id)
            }
            SRow {
                visible: screen.rates.length === 2
                label: "Refresh rate"
                Segments {
                    anchors.verticalCenter: parent.verticalCenter
                    options: screen.rates.map(m => ({ id: m.id, name: root.hz(m.rate) })).reverse()
                    current: screen.now?.id
                    onChosen: id => screen.change(id)
                }
            }
            ChoiceRow {
                visible: screen.rates.length !== 2
                label: "Refresh rate"
                options: screen.rates.map(m => ({ id: m.id, name: root.hz(m.rate) }))
                current: screen.now?.id
                onChosen: id => screen.change(id)
            }
            ChoiceRow {
                label: "Scale"
                options: screen.modelData.scales.map(s => ({ id: s, name: Math.round(s * 100) + "%" }))
                current: screen.modelData.scale
                onChosen: s => Prefs.tryDisplay(["scale", screen.modelData.name, s], ["scale", screen.modelData.name, screen.modelData.scale])
            }
            SwitchRow {
                visible: !screen.modelData.panel
                label: "HDR"
                on: screen.modelData.hdr
                onToggled: Prefs.tryDisplay(["hdr", screen.modelData.name, on ? "off" : "on"], ["hdr", screen.modelData.name, on ? "on" : "off"])
            }
        }
    }
    SGroup {
        title: "Light"
        SliderRow { visible: Vars.canDim; label: "Brightness"; icon: "sun"; level: Vars.brightness / 100; onMoved: v => Sys.setBrightness(Math.max(1, Math.round(v * 100))) }
        SwitchRow { label: "Night light"; sub: "Warmer colors that are easier on the eyes"; icon: "moon-stars"; on: root.eye.state === "connected"; onToggled: Sys.toggleEye() }
        SliderRow { visible: root.eye.state === "connected"; label: "Warmth"; level: (root.eye.strength ?? 0) / 100; onMoved: v => Sys.setEye(Math.max(1, Math.round(v * 100))) }
    }
    T {
        x: 2
        width: parent.width - 4
        text: "Resolution, refresh rate and scale go back to your usual layout when you plug in a screen or log in again."
        font.pixelSize: 12
        color: Theme.fg1
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
}
