import QtQuick
import Quickshell
import qs
import qs.components
import qs.services

Column {
    width: parent ? parent.width : 0
    spacing: 26
    SGroup {
        title: "Output"
        SliderRow { label: "Volume"; icon: Audio.icon; level: Audio.muted ? 0 : Audio.volume; onMoved: v => Audio.setVolume(v) }
        Repeater {
            model: Audio.sinks
            PickRow { required property var modelData; icon: modelData.icon; label: modelData.label; picked: modelData.active; onClicked: Center.route(modelData.name) }
        }
        SRow {
            visible: Center.output !== null
            label: "Test the sound"
            SBtn { text: "Play"; onClicked: Quickshell.execDetached(["pw-play", "--target", Center.output.name, "/usr/share/sounds/alsa/Front_Center.wav"]) }
        }
        SwitchRow {
            visible: Center.output !== null
            label: "Prefer " + Center.currentAudio
            sub: "Switch to it whenever it connects and no screen is plugged in"
            on: Center.output !== null && Center.prefs.output === Center.output.name
            onToggled: Center.prefs.output = on ? "" : Center.output.name
        }
    }
    SGroup {
        visible: Audio.source !== null
        title: "Input"
        SliderRow { label: "Microphone"; icon: Audio.micMuted ? "microphone-slash" : "microphone"; level: Audio.micMuted ? 0 : Audio.micVolume; onMoved: v => Audio.setMicVolume(v) }
        SwitchRow { label: "Mute the microphone"; on: Audio.micMuted; onToggled: Audio.toggleMic() }
        Repeater {
            model: Audio.sources.length > 1 ? Audio.sources : []
            PickRow { required property var modelData; icon: "microphone"; label: modelData.label; picked: modelData.active; onClicked: Audio.setSource(modelData.name) }
        }
    }
    SGroup {
        visible: Audio.apps.length > 0
        title: "Apps"
        Repeater {
            model: Audio.apps
            SliderRow {
                required property var modelData
                iconPath: Audio.appIcon(modelData)
                label: Audio.appName(modelData)
                level: modelData.audio && !modelData.audio.muted ? modelData.audio.volume : 0
                onMoved: v => Audio.setAppVolume(modelData, v)
            }
        }
    }
    SGroup {
        title: "Speaker tuning"
        SRow {
            label: "Load a profile"
            Row {
                spacing: 6
                Repeater {
                    model: [["Music", "Music"], ["Movies", "Movie"], ["Games", "Game"], ["Calls", "Calls"]]
                    SBtn { required property var modelData; text: modelData[0]; onClicked: Center.act("preset", modelData[1]) }
                }
            }
        }
        SRow { label: "Open EasyEffects"; clickable: true; nav: true; onClicked: Apps.run(["easyeffects"], "") }
        SRow { label: "Open the mixer"; clickable: true; nav: true; onClicked: Audio.mixer() }
    }
}
