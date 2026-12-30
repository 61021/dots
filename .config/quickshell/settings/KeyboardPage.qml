import QtQuick
import qs
import qs.components
import qs.services

Column {
    id: root
    width: parent ? parent.width : 0
    spacing: 26
    readonly property var d: Prefs.data.keyboard ?? ({})
    readonly property var layouts: d.layouts ?? []
    function nameOf(id: string): string { return (d.names ?? []).find(n => n.id === id)?.name ?? id; }
    SGroup {
        title: "Layouts"
        note: root.layouts.length > 1 ? "Caps Lock picks the first, Shift + Caps Lock the last." : ""
        aside: SBtn { visible: root.layouts.length < 4; text: "Add"; onClicked: Prefs.sub = "layouts" }
        Repeater {
            model: root.layouts
            SRow {
                id: row
                required property string modelData
                icon: "translate"
                label: root.nameOf(modelData)
                ForgetBtn { visible: root.layouts.length > 1; ask: "Remove?"; onConfirmed: Prefs.setLayouts(root.layouts.filter(l => l !== row.modelData)) }
            }
        }
    }
    SGroup {
        title: "Typing"
        SliderRow {
            label: "Repeat delay"
            sub: "How long before a held key repeats"
            steps: 16
            level: ((root.d.repeatDelay ?? 600) - 200) / 800
            say: v => Math.round(200 + v * 800) + " ms"
            onSettled: v => Prefs.hypr("keyboard", "repeatDelay", Math.round(200 + v * 800))
        }
        SliderRow {
            label: "Repeat speed"
            steps: 14
            level: ((root.d.repeatRate ?? 25) - 10) / 70
            say: v => Math.round(10 + v * 70) + "/s"
            onSettled: v => Prefs.hypr("keyboard", "repeatRate", Math.round(10 + v * 70))
        }
        SRow {
            visible: (root.d.light ?? -1) >= 0
            label: "Keyboard light"
            Segments {
                anchors.verticalCenter: parent.verticalCenter
                options: ["Off", "Low", "Medium", "High"].slice(0, (root.d.lightMax ?? 3) + 1).map((n, i) => ({ id: i, name: n }))
                current: root.d.light
                onChosen: v => { Prefs.put("keyboard", { light: v }); Prefs.act("light", v); }
            }
        }
    }
    SGroup {
        SRow { label: "Keyboard shortcuts"; sub: "Everything the keyboard can do here"; clickable: true; nav: true; onClicked: Prefs.sub = "shortcuts" }
    }
}
