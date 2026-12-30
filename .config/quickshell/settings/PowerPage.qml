import QtQuick
import qs
import qs.components
import qs.services

Column {
    id: root
    width: parent ? parent.width : 0
    spacing: 26
    readonly property var idle: Prefs.data.power?.idle ?? ({})
    readonly property int health: Power.health || (Center.data.health ?? 0)
    function minutes(list: var, now: var): var {
        const all = now && !list.includes(now) ? list.concat([now]).sort((a, b) => a - b) : list;
        return all.map(m => ({ id: m, name: m < 60 ? m + (m === 1 ? " minute" : " minutes") : m % 60 ? Math.floor(m / 60) + " h " + m % 60 + " min" : m / 60 + (m === 60 ? " hour" : " hours") }));
    }
    function mode(name: string): void {
        if (name === "performance" && !Center.data.strong) Prefs.say("Performance needs the full-power charger.", true);
        else Power.setProfile(name);
    }

    SGroup {
        visible: Power.present
        title: "Battery"
        Rectangle {
            readonly property bool isRow: true
            width: parent.width
            height: 82
            color: Theme.bg1
            topLeftRadius: 14
            topRightRadius: 14
            T { x: 16; y: 14; text: Power.label; font.pixelSize: 20; font.styleName: "SemiBold"; color: Theme.fgHi; tnum: true }
            T { anchors.right: parent.right; anchors.rightMargin: 16; y: 20; text: [Power.status, Power.time].filter(Boolean).join(" · "); color: Theme.fg1; tnum: true }
            Rectangle {
                x: 16; y: 54
                width: parent.width - 32
                height: 10
                radius: 5
                color: Qt.rgba(1, 1, 1, 0.12)
                Rectangle { width: Math.max(10, parent.width * Power.percent / 100); height: 10; radius: 5; color: Power.level === "critical" ? Theme.error : Power.level === "low" ? Theme.warning : Theme.success }
                Rectangle { x: Math.round(parent.width * Power.limit / 100); y: -3; width: 2; height: 16; color: Theme.fg1; visible: Power.limit < 100 }
            }
        }
        SRow { visible: root.health > 0; label: "Battery health"; sub: "What a full charge holds compared to new"; value: root.health + "%" }
        SRow {
            label: "Stop charging at"
            sub: "A lower limit keeps the battery healthy for longer"
            Segments {
                anchors.verticalCenter: parent.verticalCenter
                options: [60, 80, 100].map(n => ({ id: n, name: n + "%" }))
                current: Power.limit
                onChosen: n => Center.act("limit", n)
            }
        }
        SRow { label: "Charge to 100% once"; sub: "For a long day out; the limit comes back after"; SBtn { text: "Charge"; onClicked: Center.act("limit", "once") } }
    }
    SGroup {
        title: "Power mode"
        PickRow { icon: "qs-lightning"; label: "Performance"; sub: "Fastest, with more heat and fan noise"; picked: Power.profile === "performance"; onClicked: root.mode("performance") }
        PickRow { icon: "qs-scales"; label: "Balanced"; sub: "For everyday use"; picked: Power.profile === "balanced"; onClicked: root.mode("balanced") }
        PickRow { icon: "qs-leaf"; label: "Power saver"; sub: "Slower, cooler and longer on battery"; picked: Power.profile === "power-saver"; onClicked: root.mode("power-saver") }
    }
    SGroup {
        title: "When you step away"
        ChoiceRow { label: "Dim the screen"; options: root.minutes([1, 2, 5, 8, 10, 15, 30], root.idle.dim); current: root.idle.dim; onChosen: m => Prefs.act("idle", "dim", m) }
        ChoiceRow { label: "Lock the screen"; options: root.minutes([1, 2, 5, 10, 15, 30, 60], root.idle.lock); current: root.idle.lock; onChosen: m => Prefs.act("idle", "lock", m) }
        ChoiceRow { label: "Turn the screen off"; options: root.minutes([2, 5, 10, 11, 15, 30, 60], root.idle.off); current: root.idle.off; onChosen: m => Prefs.act("idle", "off", m) }
        ChoiceRow { label: "Sleep"; options: root.minutes([10, 15, 30, 60, 120, 180], root.idle.sleep); current: root.idle.sleep; onChosen: m => Prefs.act("idle", "sleep", m) }
        SRow {
            label: "Keep awake"
            sub: Center.remaining > 0 ? Center.remaining + " min left" : "No dimming, locking or sleep for a while"
            subColor: Center.remaining > 0 ? Theme.success : Theme.fg1
            SBtn { visible: Center.remaining > 0; text: "Stop"; onClicked: Center.act("caffeine", 0) }
            Segments {
                anchors.verticalCenter: parent.verticalCenter
                visible: Center.remaining === 0
                options: [{ id: 30, name: "30 min" }, { id: 60, name: "1 h" }, { id: 120, name: "2 h" }]
                onChosen: m => Center.act("caffeine", m)
            }
        }
    }
}
