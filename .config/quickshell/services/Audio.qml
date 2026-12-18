pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs

// Volume and mute straight from PipeWire, so the slider and the keys never
// wait on a process. scripts/audio-meta.sh adds what the binding can't tell:
// the outputs by their port name, and which app is recording.
Singleton {
    id: root

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource

    // Apps with an open playback stream; the mixers' own and one-shot event players stay out.
    readonly property var apps: Pipewire.nodes.values.filter(n => n.type === PwNodeType.AudioOutStream && n.audio && !/easyeffects|pavucontrol|pw-play|pw-cat|kw-volume-tone/i.test(n.name))

    PwObjectTracker {
        objects: [root.sink, root.source, root.toneNode].concat(root.apps ?? [])
    }

    // A held sound slider plays a steady tone (scripts/volume-tone.py, which
    // stays silent when something already plays). The output's slider needs
    // nothing more; for an app's slider the tone takes that app's level.
    property var toneFor: null
    readonly property PwNode toneNode: Pipewire.nodes.values.find(n => n.isStream && n.name === "kw-volume-tone") ?? null
    Process {
        id: tone
        command: [Theme.script("volume-tone.py")]
    }
    Binding {
        when: root.toneNode !== null && root.toneNode.audio !== null
        target: root.toneNode ? root.toneNode.audio : null
        property: "volume"
        value: !root.toneFor || !root.toneFor.audio ? 1 : root.toneFor.audio.muted ? 0 : root.toneFor.audio.volume
    }
    function holdTone(on: bool, app: var): void {
        toneFor = on ? (app ?? null) : null;
        tone.running = on;
    }

    // The same 0..1 scale wpctl and the volume keys use.
    readonly property real volume: sink && sink.audio ? sink.audio.volume : 0
    readonly property int percent: Math.round(volume * 100)
    readonly property bool muted: sink && sink.audio ? sink.audio.muted : false
    readonly property bool micMuted: source && source.audio ? source.audio.muted : false
    readonly property real micVolume: source && source.audio ? source.audio.volume : 0
    // Earphones, headphones and headsets (USB, Bluetooth or the headphone jack) show as such.
    readonly property bool onHeadphones: sinks.some(s => s.active && s.icon === "bt-headphones")
    // Nothing can be heard: the icon turns red.
    readonly property bool silent: muted || !sink || percent === 0
    readonly property string icon: muted || !sink ? "speaker-simple-x-alert" : (onHeadphones ? "headset" : percent >= 66 ? "speaker-simple-high" : percent > 0 ? "speaker-simple-low" : "speaker-simple-none") + (silent ? "-alert" : "")

    property var sinks: []       // [{name, label, icon, active}]
    property var sources: []     // [{name, label, active}], real inputs only
    property string micApp: ""   // an app recording from a real input

    Listener {
        command: [Theme.script("audio-meta.sh")]
        onLine: text => {
            try {
                const o = JSON.parse(text);
                root.sinks = o.sinks;
                root.sources = o.sources;
                root.micApp = o.mic_app;
            } catch (e) {}
        }
    }

    // Dragging or stepping the volume unmutes, as the keys do.
    function setVolume(v: real): void {
        if (!sink || !sink.audio) return;
        const c = Math.max(0, Math.min(1, v));
        sink.audio.muted = false;
        sink.audio.volume = c;
    }
    function step(delta: real): void {
        setVolume(Math.round((volume + delta) * 100) / 100);
        Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/kw-volume-sound"]);
    }
    function toggleMute(): void {
        if (sink && sink.audio) sink.audio.muted = !sink.audio.muted;
        Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/kw-volume-sound"]);
    }
    function unmuteMic(): void {
        if (source && source.audio) source.audio.muted = false;
        Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/kw-volume-sound", "source"]);
    }
    function setSink(name: string): void {
        Quickshell.execDetached(["pactl", "set-default-sink", name]);
    }
    function setSource(name: string): void {
        Quickshell.execDetached(["pactl", "set-default-source", name]);
    }
    function setMicVolume(v: real): void {
        if (!source || !source.audio) return;
        source.audio.muted = false;
        source.audio.volume = Math.max(0, Math.min(1, v));
    }
    function toggleMic(): void {
        if (source && source.audio) source.audio.muted = !source.audio.muted;
    }
    function appName(n: var): string {
        return n.properties["application.name"] || n.name || n.description;
    }
    function appIcon(n: var): string {
        const name = appName(n);
        const entry = DesktopEntries.heuristicLookup(n.properties["application.process.binary"] || name);
        const found = Quickshell.iconPath(n.properties["application.icon-name"] || (entry ? entry.icon : "") || name.toLowerCase(), true);
        return found !== "" ? found : Quickshell.iconPath("application-x-executable");
    }
    function setAppVolume(n: var, v: real): void {
        if (!n.audio) return;
        n.audio.muted = false;
        n.audio.volume = Math.max(0, Math.min(1, v));
    }
    function mixer(): void {
        Ui.close();
        Apps.run(["pavucontrol"], "");
    }
}
