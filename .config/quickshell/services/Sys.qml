pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs

// The small feeds: privacy (screen share, camera), external drives, WARP, the synced phone, and
// the toggles whose state only a script can read (eye comfort, TV mode).
Singleton {
    id: root

    // Quick settings takes a still of the screen for its glass, which Hyprland reports as a share too.
    // While that one starts or ends the answer holds, so the bar's chip never blinks for it.
    property bool screenShared: false
    readonly property bool peeking: Ui.popup === "qs"
    onPeekingChanged: peekSettle.restart()
    function judgeShare(): void { if (!peekSettle.running) screenShared = privacy.screen > (peeking ? 1 : 0); }
    Timer {
        id: peekSettle
        interval: 500
        onTriggered: root.judgeShare()
    }
    property var privacy: ({ screen: 0, cam: false, cam_app: "" })
    property var drives: []   // [{disk, name, sub, mount}]
    property string warp: "disconnected"   // connected | connecting | disconnecting | disconnected
    property var phone: ({ connected: false, synced: false, syncing: false, files: 0, name: "Phone", battery: -1, charging: false })   // `phone listen`: Syncthing or KDE Connect
    // "S24 Ultra, 38%, charging, syncing 3 files"; no sync part while only KDE Connect has it.
    readonly property string phoneLine: {
        const p = phone;
        const parts = [p.name];
        if (p.battery >= 0) parts.push(p.battery + "%" + (p.charging ? ", charging" : ""));
        if (p.syncing) parts.push("syncing" + (p.files > 0 ? " " + p.files + (p.files === 1 ? " file" : " files") : ""));
        else if (p.synced) parts.push("in sync");
        return parts.join(", ");
    }

    Listener {
        command: [Theme.script("privacy-listen.py")]
        onLine: text => { try { root.privacy = JSON.parse(text); root.judgeShare(); } catch (e) {} }
    }
    Listener {
        command: [Theme.script("drives-listen.py")]
        onLine: text => { try { root.drives = JSON.parse(text); } catch (e) {} }
    }
    Listener {
        command: [Theme.script("warp.sh"), "listen"]
        onLine: text => { try { root.warp = JSON.parse(text).class; } catch (e) {} }
    }
    Listener {
        command: [Quickshell.env("HOME") + "/.local/bin/phone", "listen"]
        onLine: text => { try { root.phone = JSON.parse(text); } catch (e) {} }
    }

    // A click shows its direction at once; warp-cli's own stream confirms it.
    // One second of debounce, because a second click would flip it straight back.
    function toggleWarp(): void {
        if (warpHold.running || warp === "disconnecting") return;
        warpHold.start();
        if (warp === "connected" || warp === "connecting") {
            warp = "disconnecting";
            Quickshell.execDetached(["warp-cli", "disconnect"]);
        } else {
            warp = "connecting";
            Quickshell.execDetached(["warp-cli", "connect"]);
        }
    }
    Timer { id: warpHold; interval: 1000 }

    function ejectDrive(d: var): void {
        Quickshell.execDetached([Theme.script("drive-eject.sh"), d.disk, d.name]);
    }
    function openDrive(d: var): void {
        if (d.mount === "") return;
        Ui.close();
        Apps.run(["xdg-open", d.mount], "");
    }

    // kw-state.sh <name> prints {"state","detail"}; read on open and after a toggle.
    Process {
        id: stateJob
        property string name: ""
        stdout: StdioCollector {
            onStreamFinished: Vars.set(stateJob.name, text.trim())
        }
    }
    property var pendingStates: []
    function refresh(name: string): void {
        if (stateJob.running) {
            if (!pendingStates.includes(name)) pendingStates = pendingStates.concat([name]);
            return;
        }
        stateJob.name = name;
        stateJob.exec([Theme.script("kw-state.sh"), name]);
    }
    Connections {
        target: stateJob
        function onExited() {
            if (root.pendingStates.length === 0) return;
            const next = root.pendingStates[0];
            root.pendingStates = root.pendingStates.slice(1);
            root.refresh(next);
        }
    }

    Process {
        id: brightJob
        command: [Theme.script("brightness.sh"), "get"]
        stdout: StdioCollector {
            onStreamFinished: {
                // Nothing back: no screen here can be dimmed (docked on a
                // monitor without DDC/CI), and the bar folds away.
                const pct = text.trim();
                Vars.canDim = pct !== "";
                if (pct !== "") Vars.set("brightness", pct);
            }
        }
    }
    function readBrightness(): void {
        if (!brightJob.running) brightJob.running = true;
    }
    // Docking or undocking changes which screen the bar moves.
    Connections {
        target: Quickshell
        function onScreensChanged() {
            root.readBrightness();
        }
    }
    // A drag sends many values; at most one process every 40 ms carries the newest.
    property int brightWant: -1
    property int eyeWant: -1
    Timer {
        id: flush
        interval: 40
        onTriggered: {
            if (root.brightWant >= 0) Quickshell.execDetached([Theme.script("brightness.sh"), "set", String(root.brightWant)]);
            if (root.eyeWant >= 0) Quickshell.execDetached([Theme.script("eye-comfort.sh"), "set", String(root.eyeWant)]);
            root.brightWant = -1;
            root.eyeWant = -1;
        }
    }
    function setBrightness(pct: int): void {
        Vars.brightness = pct;
        brightWant = pct;
        flush.start();
    }
    function setEye(strength: int): void {
        const e = Vars.eye;
        Vars.eye = { state: strength > 0 ? "connected" : "disconnected", detail: e.detail, strength: strength };
        eyeWant = strength;
        flush.start();
    }
    function toggleEye(): void {
        Quickshell.execDetached([Theme.script("eye-comfort.sh"), "toggle"]);
    }
    function toggleTv(): void {
        tvJob.running = true;
    }
    Process {
        id: tvJob
        command: [Theme.script("tv-mode.sh"), "toggle"]
        onExited: root.refresh("tv")
    }

    Component.onCompleted: {
        refresh("eye");
        refresh("tv");
        readBrightness();
    }
}
