import QtQuick
import qs
import qs.components
import qs.services

// Sound, as in GNOME's volume menu: the outputs with the active one checked,
// the microphone's level and its inputs, then a level per app that has sound
// open. A slider's icon mutes it.
MenuCard {
    Repeater {
        model: Audio.sinks
        MenuRow {
            required property var modelData
            icon: modelData.icon
            label: modelData.label
            checkable: true
            picked: modelData.active
            onClicked: Audio.setSink(modelData.name)
        }
    }

    Sep { visible: Audio.source !== null }
    BigSlider {
        width: parent.width
        visible: Audio.source !== null
        inset: true
        icon: Audio.micMuted ? "microphone-slash" : "microphone"
        label: Audio.micMuted ? "Microphone muted" : "Microphone"
        iconTappable: true
        value: Audio.micMuted ? 0 : Math.min(1, Audio.micVolume)
        onMoved: v => Audio.setMicVolume(v)
        onIconClicked: Audio.toggleMic()
    }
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

    Sep { visible: Audio.apps.length > 0 }
    Repeater {
        model: Audio.apps
        Item {
            id: app
            required property var modelData
            width: parent.width
            height: 42
            BigSlider {
                width: parent.width
                inset: true
                iconPath: Audio.appIcon(app.modelData)
                label: Audio.appName(app.modelData) + (app.modelData.audio && app.modelData.audio.muted ? " muted" : "")
                iconTappable: true
                opacity: app.modelData.audio && app.modelData.audio.muted ? 0.55 : 1
                value: app.modelData.audio && !app.modelData.audio.muted ? Math.min(1, app.modelData.audio.volume) : 0
                onMoved: v => Audio.setAppVolume(app.modelData, v)
                onIconClicked: if (app.modelData.audio) app.modelData.audio.muted = !app.modelData.audio.muted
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
