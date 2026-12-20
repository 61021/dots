import QtQuick
import qs
import qs.components
import qs.services

// Sound in three named groups, since an output and an input can share a
// device's name: Output (where sound goes), Input (which microphone, then
// its level), Apps (a level per app with sound open). A level's icon mutes it.
MenuCard {
    Caption { text: "Output" }
    Repeater {
        model: Audio.sinks
        MenuRow {
            required property var modelData
            icon: modelData.icon
            label: modelData.label
            checkable: true
            picked: modelData.active
            onClicked: Center.route(modelData.name)
        }
    }

    MenuRow {
        visible: Ui.popup === "qs"
        label: "Output preferences and presets"
        sub: Center.headset ? Center.device(Center.headset) : "Remember output · speaker test · EasyEffects"
        submenu: true
        onClicked: Center.open("audio")
    }
    Sep { visible: Audio.source !== null }
    Caption { visible: Audio.source !== null; text: "Input" }
    Repeater {
        model: Audio.sources.length > 1 ? Audio.sources : []
        MenuRow {
            required property var modelData
            icon: "microphone"
            label: modelData.label
            checkable: true
            picked: modelData.active
            onClicked: Audio.setSource(modelData.name)
        }
    }
    Item { width: 1; height: 4; visible: Audio.sources.length > 1 }
    BigSlider {
        width: parent.width
        visible: Audio.source !== null
        inset: true
        icon: Audio.micMuted ? "microphone-slash" : "microphone"
        label: Audio.micMuted ? "Muted" : ""
        iconTappable: true
        value: Audio.micMuted ? 0 : Math.min(1, Audio.micVolume)
        onMoved: v => Audio.setMicVolume(v)
        onIconClicked: Audio.toggleMic()
    }

    Sep { visible: Audio.apps.length > 0 }
    Caption { visible: Audio.apps.length > 0; text: "Apps" }
    // Four apps show at once; past that the group scrolls, so a pile of
    // tabs and games never pushes the menu off the screen.
    Scroller {
        id: appList
        cap: 4 * 38 + 3 * 2
        visible: Audio.apps.length > 0
        Column {
            // Room for the scroll bar once the list scrolls, so it never sits on a level.
            width: Audio.apps.length > 4 ? appList.width - 8 : appList.width
            spacing: 2
            Repeater {
                model: Audio.apps
                Item {
                    id: app
                    required property var modelData
                    readonly property bool muted: modelData.audio ? modelData.audio.muted : false
                    width: parent.width
                    height: 38
                    BigSlider {
                        width: parent.width
                        inset: true
                        iconPath: Audio.appIcon(app.modelData)
                        label: Audio.appName(app.modelData)
                        iconTappable: true
                        opacity: app.muted ? 0.55 : 1
                        value: app.modelData.audio && !app.muted ? Math.min(1, app.modelData.audio.volume) : 0
                        onMoved: v => Audio.setAppVolume(app.modelData, v)
                        onDraggingChanged: Audio.holdTone(dragging, app.modelData)
                        onIconClicked: if (app.modelData.audio) app.modelData.audio.muted = !app.muted
                    }
                }
            }
        }
    }
    Sep {}
    MenuRow {
        icon: "gear-six"
        label: "Sound settings"
        onClicked: Audio.mixer()
    }
}
