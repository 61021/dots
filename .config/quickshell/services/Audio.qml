pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs

// Volume and mute straight from PipeWire, so the slider and the keys never
// wait on a process. scripts/audio-meta.sh adds what the binding can't tell:
// the outputs by their port name, and which app is recording.
Singleton {
    id: root

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource

    PwObjectTracker {
        objects: [root.sink, root.source]
    }

    // The same 0..1 scale wpctl and the volume keys use.
    readonly property real volume: sink && sink.audio ? sink.audio.volume : 0
    readonly property int percent: Math.round(volume * 100)
    readonly property bool muted: sink && sink.audio ? sink.audio.muted : false
    readonly property bool micMuted: source && source.audio ? source.audio.muted : false
    readonly property string icon: muted || !sink ? "speaker-x" : percent >= 66 ? "speaker-high" : percent > 0 ? "speaker-low" : "speaker-none"

    property var sinks: []       // [{name, label, icon, active}]
    property string micApp: ""   // an app recording from a real input

    Listener {
        command: [Theme.script("audio-meta.sh")]
        onLine: text => {
            try {
                const o = JSON.parse(text);
                root.sinks = o.sinks;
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
    function mixer(): void {
        Ui.close();
        Quickshell.execDetached(["pavucontrol"]);
    }
}
