import QtQuick
import qs
import qs.components
import qs.services

Column {
    width: parent ? parent.width : 0
    spacing: 26

    component Device: SRow {
        id: dev
        required property var modelData
        property bool mine: true
        icon: "bt-" + modelData.icon + (modelData.conn ? "-active" : "")
        label: modelData.name
        sub: Bt.d.busy === modelData.path ? Bt.d.act : modelData.sub
        subColor: modelData.conn ? Theme.success : Theme.fg1
        value: modelData.bat >= 0 ? modelData.bat + "%" : ""
        busy: Bt.d.busy === modelData.path
        clickable: true
        onClicked: Bt.rowClick(modelData, mine)
        ForgetBtn { visible: dev.mine; onConfirmed: Bt.send(["forget", dev.modelData.path]) }
    }

    SGroup {
        SwitchRow { label: "Bluetooth"; sub: Bt.d.on ? "Nearby devices see this laptop as \u201cruna\u201d while you pair" : ""; on: Bt.d.on; onToggled: Bt.power(!Bt.d.on) }
    }
    T { visible: text !== ""; x: 2; width: parent.width; text: Bt.d.err; color: Theme.error; wrapMode: Text.Wrap; elide: Text.ElideNone }
    SGroup {
        visible: Bt.d.on && Bt.list.mine.length > 0
        title: "My devices"
        Repeater { model: Bt.list.mine; Device {} }
    }
    SGroup {
        visible: Bt.d.on
        title: "Nearby"
        note: "Put the device in pairing mode, then click it here."
        aside: IconBtn { width: 32; height: 32; radius: 10; icon: "arrows-clockwise"; pulse: Bt.d.scanning; tip: "Search again"; onClicked: Bt.rescan() }
        Repeater { model: Bt.list.nearby; Device { mine: false } }
        SRow { visible: Bt.list.nearby.length === 0; label: Bt.d.scanning ? "Searching" : "Nothing new nearby"; labelColor: Theme.fg1 }
    }
}
