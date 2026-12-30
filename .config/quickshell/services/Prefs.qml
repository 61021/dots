pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs

// The Settings window (settings/SettingsWindow.qml): which page shows, the values scripts/settings.py
// reads for it, and the changes it makes.
Singleton {
    id: root

    property bool shown: false
    property string page: "wifi"
    property string sub: ""      // a page inside the page: saved | layouts | shortcuts | zones
    property var data: ({})      // page -> values
    property string message: ""
    property bool failed: false
    property var menu: null      // the open dropdown: {item, options, current, run}
    property var trial: null     // a display change waiting to be kept: {undo, left}

    readonly property var pages: [
        { id: "wifi", name: "Wi-Fi", icon: "qs-wifi" },
        { id: "network", name: "Network", icon: "globe-simple" },
        { id: "bt", name: "Bluetooth", icon: "bt-bluetooth" },
        { id: "display", name: "Displays", icon: "monitor", gap: true },
        { id: "audio", name: "Sound", icon: "speaker-high" },
        { id: "power", name: "Power", icon: "battery-charging-vertical" },
        { id: "appearance", name: "Appearance", icon: "palette", gap: true },
        { id: "notifications", name: "Notifications", icon: "bell" },
        { id: "apps", name: "Apps", icon: "squares-four" },
        { id: "mouse", name: "Mouse and touchpad", icon: "mouse-simple", gap: true },
        { id: "keyboard", name: "Keyboard", icon: "keyboard" },
        { id: "phone", name: "Phone", icon: "device-mobile", gap: true },
        { id: "system", name: "System", icon: "info" }
    ]
    readonly property var subs: ({ saved: "Saved networks", layouts: "Add a layout", shortcuts: "Keyboard shortcuts", zones: "Time zone" })
    readonly property var homes: ({ saved: "wifi", layouts: "keyboard", shortcuts: "keyboard", zones: "system" })
    readonly property string title: subs[sub] ?? pages.find(p => p.id === page)?.name ?? "Settings"
    // Names other parts of the shell and `kw settings NAME` use.
    readonly property var aliases: ({ vpn: "network", warp: "network", bluetooth: "bt", displays: "display", sound: "audio", battery: "power", dnd: "notifications", wallpaper: "appearance", about: "system", touchpad: "mouse" })
    // What search finds beyond the page names.
    readonly property var index: [
        ["wifi", "Known networks"], ["wifi", "Saved networks", "forget password", "saved"], ["wifi", "Metered network", "data saver hotspot limit"],
        ["network", "VPN", "dev2 authenticator openvpn"], ["network", "Cloudflare WARP", "1.1.1.1 vpn"], ["network", "Wired", "ethernet cable lan"],
        ["bt", "Pair a device", "headphones controller"],
        ["display", "Brightness"], ["display", "Night light", "eye comfort warm blue"], ["display", "Resolution"], ["display", "Refresh rate", "hz 120 60"], ["display", "Scale", "size zoom"], ["display", "HDR", "tv"], ["display", "Arrangement", "mirror extend external tv"],
        ["audio", "Output device", "speakers headphones"], ["audio", "Microphone", "input"], ["audio", "App volumes", "mixer"], ["audio", "Sound profile", "easyeffects dolby equalizer"],
        ["power", "Charge limit", "battery 80 health"], ["power", "Power mode", "performance balanced saver"], ["power", "Lock the screen", "idle timeout"], ["power", "Sleep", "suspend hibernate idle"], ["power", "Keep awake", "caffeine"],
        ["appearance", "Wallpaper", "background picture"], ["appearance", "Window animations", "motion"],
        ["notifications", "Do not disturb", "dnd quiet"], ["notifications", "Banners by app", "mute"],
        ["apps", "Default apps", "browser open with"], ["apps", "Open at login", "startup autostart"],
        ["mouse", "Pointer speed", "sensitivity"], ["mouse", "Natural scrolling", "direction"], ["mouse", "Tap to click"], ["mouse", "Scroll speed"],
        ["keyboard", "Keyboard layouts", "language arabic english input"], ["keyboard", "Keyboard shortcuts", "keys binds", "shortcuts"], ["keyboard", "Keyboard light", "backlight"], ["keyboard", "Key repeat", "delay"],
        ["phone", "Ring my phone", "find s24"],
        ["system", "Storage", "disk space"], ["system", "Time zone", "clock date", "zones"], ["system", "Software update", "pacman paru upgrade"], ["system", "About this laptop", "cpu memory kernel version"]
    ]

    function open(name: string): void {
        const want = aliases[name] ?? name;
        if (pages.some(p => p.id === want)) go(want, "");
        else if (homes[want]) go(homes[want], want);
        Ui.close();
        // Open somewhere else: map it again, so it comes up here.
        if (shown && !focused) shown = false;
        Qt.callLater(() => root.shown = true);
    }
    readonly property bool focused: shown && Hyprland.activeToplevel?.wayland?.appId === "org.quickshell" && Hyprland.activeToplevel?.title === "Settings"
    function toggle(): void {
        if (focused) shown = false;
        else open(page);
    }
    function go(name: string, inner: string): void {
        menu = null;
        page = name;
        sub = inner;
    }
    onPageChanged: load()
    onSubChanged: load()
    onShownChanged: {
        menu = null;
        if (shown) load();
        else {
            sub = "";
            if (trial) revert();
        }
    }

    readonly property var readable: ["display", "power", "appearance", "mouse", "keyboard", "apps", "system", "zones", "saved"]
    property var reads: []
    function load(): void {
        if (!shown) return;
        const name = readable.includes(sub) ? sub : page;
        if (!readable.includes(name)) return;
        if (!reads.includes(name)) reads = reads.concat([name]);
        next();
    }
    function next(): void {
        if (reader.running || reads.length === 0) return;
        reader.name = reads[0];
        reads = reads.slice(1);
        reader.exec([Theme.script("settings.py"), "read", reader.name]);
    }
    Process {
        id: reader
        property string name: ""
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.put(reader.name, JSON.parse(text)); }
                catch (e) { root.say(text.trim() || "Couldn't read these settings.", true); }
            }
        }
        onExited: Qt.callLater(root.next)
    }
    function put(name: string, values: var): void {
        const all = Object.assign({}, data);
        all[name] = Object.assign({}, all[name] ?? {}, values);
        data = all;
    }

    // Changes run one after another; a newer value for the same setting replaces one still waiting.
    property var queue: []
    function act(...args): void {
        const words = args.map(String);
        const same = q => q[0] === words[0] && ["hypr", "light", "idle"].includes(words[0]) && (words[0] === "light" || q[1] === words[1]);
        queue = queue.filter(q => !same(q)).concat([words]);
        pump();
    }
    function pump(): void {
        if (writer.running || queue.length === 0) return;
        const words = queue[0];
        queue = queue.slice(1);
        writer.exec([Theme.script("settings.py")].concat(words));
    }
    Process {
        id: writer
        stdout: StdioCollector { id: answer }
        onExited: code => {
            if (code) root.say(answer.text.trim() || "It did not work.", true);
            if (root.queue.length > 0) Qt.callLater(root.pump);
            else root.load();
        }
    }
    function hypr(from: string, key: string, value: var): void {
        put(from, { [key]: value });
        act("hypr", key, JSON.stringify(value));
    }
    function setLayouts(list: var): void {
        put("keyboard", { layouts: list });
        act("hypr", "layouts", JSON.stringify(list.join(", ")));
    }
    function say(line: string, error: bool): void {
        message = line;
        failed = error;
        fade.restart();
    }
    Timer { id: fade; interval: 4000; onTriggered: root.message = "" }

    // A display change goes back by itself unless it is kept, in case the screen can't be read.
    function tryDisplay(change: var, undo: var): void {
        act(...change);
        trial = { undo: undo, left: 15 };
    }
    function keep(): void { trial = null; }
    function revert(): void {
        const undo = trial?.undo;
        trial = null;
        if (undo) act(...undo);
    }
    Timer {
        interval: 1000
        repeat: true
        running: root.trial !== null
        onTriggered: {
            if (root.trial.left <= 1) root.revert();
            else root.trial = { undo: root.trial.undo, left: root.trial.left - 1 };
        }
    }
}
