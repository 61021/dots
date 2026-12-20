pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs

Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME")
    readonly property var prefs: preferences
    property var data: ({})
    property string page: "wifi"
    property string selected: ""
    property string feedback: ""
    property bool failed: false
    property double now: Date.now()
    property double baseline: -1
    readonly property string network: Net.d.metered.conn + ":" + Net.d.conn.uuid
    readonly property bool visible: ["settings", "qs", "overlay", "padmenu"].includes(Ui.popup)
    readonly property var games: data.games ?? []
    readonly property var playing: games.find(item => item.running) ?? null
    readonly property var game: games.find(item => item.id === selected) ?? playing ?? games[0] ?? null
    readonly property var displays: data.displays ?? []
    readonly property var panel: displays.find(item => item.name.startsWith("eDP")) ?? null
    readonly property var external: displays.find(item => !item.name.startsWith("eDP")) ?? null
    readonly property var output: Audio.sinks.find(item => item.active) ?? null
    readonly property var headset: Bt.d.devs.find(item => item.icon === "headphones") ?? null
    readonly property var pad: Bt.d.devs.find(item => item.icon === "game-controller") ?? null
    readonly property string padLine: pad ? device(pad) : "No Bluetooth controller"
    readonly property string gpu: data.gpu === "suspended" ? "NVIDIA asleep" : data.gpu === "active" ? "NVIDIA awake" : "NVIDIA state unavailable"
    readonly property string thermal: [temperature("k10temp", "CPU"), temperature("amdgpu", "AMD"), data.ram ? data.ram + " GiB RAM" : ""].filter(Boolean).join("  ·  ")
    readonly property string usage: baseline < 0 || data.count === undefined ? "Measuring…" : (Math.max(0, data.count - baseline) / 1048576).toFixed(1) + " MiB this session"
    readonly property string dnd: Notifs.deadline === -2 ? "Until game ends" : Notifs.deadline > 0 ? "Until " + Qt.formatTime(new Date(Notifs.deadline), "hh:mm") : Notifs.paused ? "Banners paused" : "Banners on"
    readonly property int remaining: Math.max(0, Math.ceil(((data.caffeine ?? 0) - now / 1000) / 60))
    readonly property string mode: session.mode
    readonly property string reason: !data.strong ? "Battery or low-power charger" : mode ? mode + " mode" : playing && data.auto ? "Steam · " + playing.tier + " requested" : "System or manual selection"
    readonly property string downloads: data.pause || data.downloads?.join(" · ") || "No active transfers"
    readonly property string profile: Power.profile === "performance" ? "Performance" : Power.profile === "power-saver" ? "Power saver" : "Balanced"
    readonly property string currentAudio: output?.label || "No output"
    readonly property string gameLine: [playing?.title, playing ? playing.minutes + " min" : "", profile, data.renderer ? data.renderer + " in use" : ""].filter(Boolean).join(" · ")
    // The connections he wants a full page for (his ask 2026-12-20: "bluetooth, audio, monitors display wifi
    // vpn"); Codex's battery, gaming and notification pages were dropped the same day.
    readonly property var sections: ["wifi", "bt", "audio", "display", "vpn"]
    readonly property var names: ({ wifi: "Wi-Fi", bt: "Bluetooth", vpn: "VPN", general: "General", appearance: "Appearance", bar: "Top Bar", center: "Control Center", dnd: "Notifications", display: "Displays", audio: "Audio", battery: "Battery", game: "Gaming", controller: "Controller", phone: "Phone", automation: "Automations", maintenance: "Maintenance", about: "About", mic: "Microphone", caffeine: "Stay awake", performance: "Performance", capture: "Screenshot", downloads: "Downloads", keyboard: "Keyboard", effects: "Audio effects", backup: "Backup", clipboard: "Clipboard" })
    readonly property var extras: ({ dnd: "bell", mic: "microphone", display: "monitor", game: "bt-game-controller", caffeine: "moon", phone: "bt-device-mobile", controller: "bt-game-controller", performance: "gauge", capture: "camera", downloads: "hard-drive", keyboard: "bt-keyboard", effects: "music-notes", backup: "cloud-check", clipboard: "list" })

    // kw-dictate writes listening, then writing, then empties it.
    readonly property string dictation: dictateFile.text().trim()
    FileView {
        id: dictateFile
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/kw-dictate.state"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    }
    FileView {
        path: root.home + "/.local/state/kw/center.json"
        blockLoading: true
        printErrors: false
        onAdapterUpdated: writeAdapter()
        JsonAdapter {
            id: preferences
            property bool compact: false
            property bool activities: true
            property bool media: true
            property bool cards: true
            property bool labels: true
            property bool gameDnd: false
            property string output: ""
        }
    }
    FileView {
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/kw-mode.json"
        blockLoading: true
        printErrors: false
        onAdapterUpdated: writeAdapter()
        JsonAdapter {
            id: session
            property string mode: ""
            property string restore: "{}"
        }
    }
    function temperature(key: string, label: string): string {
        const value = data.temps?.[key];
        return value === undefined ? "" : label + " " + value + "°";
    }
    function device(item: var): string { return item.name + (item.bat >= 0 ? " · " + item.bat + "%" : ""); }
    function open(name: string): void {
        if (!sections.includes(name)) return;
        page = name;
        Ui.open("settings", "");
    }
    function flash(message: string, error: bool): void {
        feedback = message;
        failed = error;
        dismiss.restart();
    }
    Timer { id: dismiss; interval: 2600; onTriggered: root.feedback = "" }
    function refresh(): void {
        if (probe.running) { retry.restart(); return; }
        probe.exec([Theme.script("center.py"), visible || baseline < 0 ? "status" : "background"]);
    }
    Timer { id: retry; interval: 400; onTriggered: root.refresh() }
    Timer {
        interval: root.visible ? 5000 : root.playing || root.data.recording || Notifs.deadline === -2 ? 10000 : 30000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
    onVisibleChanged: if (visible) refresh()
    onNetworkChanged: { baseline = -1; retry.restart(); }
    Process {
        id: probe
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text.trim()) return;
                const next = JSON.parse(text);
                const wasPlaying = root.playing !== null;
                root.data = Object.assign({}, root.data, next);
                root.now = Date.now();
                if (next.count !== undefined && (root.baseline < 0 || root.baseline > next.count)) root.baseline = next.count;
                if (!root.playing && Notifs.deadline === -2) Notifs.setPaused(false);
                if (!wasPlaying && root.playing && preferences.gameDnd && !Notifs.paused) Notifs.pauseUntil(-2);
            }
        }
        onExited: code => { if (code && root.visible) root.flash("Could not read system status", true); }
    }
    function act(...args): void {
        if (job.running) { flash("Finishing the previous action…", false); return; }
        job.exec([Theme.script("center.py")].concat(args.map(String)));
    }
    Process {
        id: job
        onExited: code => {
            if (code) root.flash("Action failed · check device or service", true);
            else root.flash("Done", false);
            Power.refreshLimit();
            retry.restart();
        }
    }
    function saveGame(item: var, field: string, value: var): void {
        if (!item) return;
        const next = Object.assign({}, item);
        next[field] = value;
        act("game", next.id, next.tier, next.fps, next.hud ? 1 : 0);
    }
    function capture(kind: string): void {
        Ui.close();
        Quickshell.execDetached([Theme.script("center.py"), "shot", kind]);
    }
    function pointer(): void {
        Quickshell.execDetached(["systemctl", "--user", "kill", "-s", "USR1", "kw-pad-desktop.service"]);
        retry.restart();
    }
    function takeover(): void {
        Quickshell.execDetached(["systemctl", "--user", "kill", "-s", "USR2", "kw-pad-desktop.service"]);
        retry.restart();
    }
    function route(name: string): void { Audio.setSink(name); }
    property bool preferredPresent: preferences.output !== "" && Audio.sinks.some(item => item.name === preferences.output)
    onPreferredPresentChanged: if (preferredPresent && output?.name !== preferences.output && !external) route(preferences.output)
    property string lastOutput: ""
    onCurrentAudioChanged: {
        if (lastOutput && output) flash("Output · " + currentAudio, false);
        lastOutput = currentAudio;
    }
    function setMode(name: string): void {
        const before = { profile: Power.profile, eye: Vars.eye.strength, dnd: Notifs.deadline, brightness: Vars.brightness };
        const values = Object.assign({}, before);
        const old = JSON.parse(session.restore);
        for (const key of Object.keys(old)) if (values[key] === old[key].applied) values[key] = old[key].previous;
        if (name === mode) name = "";
        const plans = {
            Work: {profile: "balanced", eye: 0}, Focus: {dnd: -1, eye: 25}, Gaming: {dnd: -1, eye: 0},
            Cinema: {eye: 0, dnd: -1, brightness: Math.min(values.brightness, 55)},
            Travel: {profile: "power-saver", brightness: Math.min(values.brightness, 40)},
            Night: {eye: 65, brightness: Math.min(values.brightness, 25), dnd: -1}
        };
        const restore = {};
        for (const [key, value] of Object.entries(plans[name] ?? {})) {
            if (key === "brightness" && !Vars.canDim) continue;
            if (key === "profile" && !data.strong && value !== "power-saver") continue;
            if (values[key] !== value) restore[key] = {previous: values[key], applied: value};
            values[key] = value;
        }
        session.restore = JSON.stringify(restore);
        session.mode = name;
        if (values.profile !== before.profile && (data.strong || values.profile === "power-saver")) Power.setProfile(values.profile);
        if (values.eye !== before.eye) Sys.setEye(values.eye);
        if (Vars.canDim && values.brightness !== before.brightness) Sys.setBrightness(values.brightness);
        if (values.dnd !== before.dnd) Notifs.pauseUntil(values.dnd === -2 && !playing || values.dnd > 0 && values.dnd < Date.now() ? 0 : values.dnd);
    }
}
