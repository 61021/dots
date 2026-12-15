pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Wayland
import qs

// The shell is the notification server. A notification shows as a banner
// under the clock, then stays in the date menu's list until it is dismissed
// or its app withdraws it.
//   - No banner while the date menu is open (the list shows it) or while
//     paused; a critical one always shows.
//   - Banners wait while he is away (two idle minutes) and while hovered.
//   - A notification carrying a stack tag answers a key press (touchpad,
//     profile...): it replaces the one before it and never reaches the list.
//   - Bluetooth's own toasts are dropped while Quick settings shows the change.
Singleton {
    id: root

    property bool paused: false
    property var all: []      // entries the list keeps, newest first
    property var toasts: []   // entries showing as banners, oldest first
    property var screen: null
    property int minute: 0    // bumps so ages refresh

    readonly property string home: Quickshell.env("HOME")
    readonly property bool idle: away.isIdle

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: false
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true
        onNotification: n => root.arrive(n, true)
    }
    IdleMonitor {
        id: away
        timeout: 120
        respectInhibitors: false
    }
    SystemClock {
        precision: SystemClock.Minutes
        onDateChanged: root.minute++
    }

    Component {
        id: entryType
        QtObject {
            property Notification n
            property string tag: ""
            property bool keep: true
            property double at: Date.now()
            property int duration: 8000
            property int left: 8000
            property bool hovered: false
            readonly property string app: n ? n.appName : ""
            readonly property string summary: n ? root.plain(n.summary) : ""
            readonly property string body: n ? root.plain(n.body) : ""
            readonly property bool critical: n ? n.urgency === NotificationUrgency.Critical : false
            readonly property var actions: n ? n.actions.filter(a => a.identifier !== "default") : []
        }
    }

    // Bodies arrive as loose markup from some apps: keep the words.
    function plain(text: string): string {
        return text.replace(/<[^>]*>/g, " ").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, '"').replace(/&apos;/g, "'").replace(/&amp;/g, "&").replace(/\s+/g, " ").trim();
    }

    function arrive(n: var, fresh: bool): void {
        const tag = String(n.hints["x-dunst-stack-tag"] ?? n.hints["x-canonical-private-synchronous"] ?? "");
        const critical = n.urgency === NotificationUrgency.Critical;
        if (fresh && Ui.popup === "qs" && n.appName === "blueman") return;   // left untracked: the server drops it
        n.tracked = true;

        // expireTimeout is in milliseconds; 0 (never) and -1 (the server's choice) take ours.
        const span = n.expireTimeout > 0 ? Math.round(n.expireTimeout) : critical ? 15000 : n.urgency === NotificationUrgency.Low ? 5000 : 8000;
        const entry = entryType.createObject(root, { n: n, tag: tag, keep: tag === "" && !n.transient, duration: span, left: span });
        n.closed.connect(() => root.drop(entry));

        if (tag !== "")
            for (const old of toasts.concat(all))
                if (old.tag === tag && old.n) old.n.expire();

        if (entry.keep) {
            all = [entry].concat(all);
            // The list is a tray, not an archive.
            while (all.length > 60) all[all.length - 1].n.dismiss();
        }
        if (!fresh) return;

        if (!critical && (paused || Ui.popup === "dm")) {
            if (!entry.keep) n.expire();
            return;
        }
        if (toasts.length === 0) screen = Hypr.focusedScreen();
        toasts = toasts.concat([entry]);
        if (toasts.length > 4) hide(toasts[0]);
        hooks(entry);
    }

    // kw-notif-sound picks the sound, kw-slash flashes the lid bar; both read
    // the DUNST_* variables they were written for.
    function hooks(e: var): void {
        const env = {
            DUNST_APP_NAME: e.app,
            DUNST_SUMMARY: e.summary,
            DUNST_BODY: e.body,
            DUNST_URGENCY: e.critical ? "CRITICAL" : e.n.urgency === NotificationUrgency.Low ? "LOW" : "NORMAL",
            DUNST_STACK_TAG: e.tag
        };
        Quickshell.execDetached({ command: [home + "/.local/bin/kw-notif-sound"], environment: env });
        Quickshell.execDetached({ command: [home + "/.local/bin/kw-slash"], environment: env });
    }

    // The banner goes; the notification stays in the list unless it was only ever a banner.
    function hide(e: var): void {
        toasts = toasts.filter(x => x !== e);
        if (!e.keep && e.n) e.n.expire();
    }
    function drop(e: var): void {
        toasts = toasts.filter(x => x !== e);
        all = all.filter(x => x !== e);
        // Its banner and list card are still fading out and read it meanwhile.
        e.destroy(2000);
    }
    function dismiss(e: var): void {
        if (e.n) e.n.dismiss();
        else drop(e);
    }
    // A click: the app's default action when it has one (open the chat, focus
    // the window), and the notification is done either way.
    function activate(e: var): void {
        if (!e.n) return;
        for (const a of e.n.actions)
            if (a.identifier === "default") {
                a.invoke();
                break;
            }
        dismiss(e);
    }
    function invoke(e: var, action: var): void {
        action.invoke();
        dismiss(e);
    }

    Timer {
        interval: 200
        repeat: true
        running: root.toasts.length > 0 && !away.isIdle
        onTriggered: {
            for (const e of root.toasts) {
                if (e.hovered) continue;
                e.left -= interval;
                if (e.left <= 0) root.hide(e);
            }
        }
    }
    // Back at the desk: every waiting banner gets its full time again.
    Connections {
        target: away
        function onIsIdleChanged() {
            if (!away.isIdle) for (const e of root.toasts) e.left = e.duration;
        }
    }

    // The date menu's list: one card per app and title, newest first.
    readonly property var hist: {
        const seen = {}, out = [];
        for (const e of all) {
            const key = e.app + "\u001f" + e.summary;
            if (seen[key]) seen[key].entries.push(e);
            else {
                seen[key] = { key: key, entries: [e] };
                out.push(seen[key]);
            }
        }
        return out;
    }
    function age(at: double): string {
        minute;
        const s = Math.floor((Date.now() - at) / 1000);
        return s < 60 ? "now" : s < 3600 ? Math.floor(s / 60) + "m" : s < 86400 ? Math.floor(s / 3600) + "h" : Math.floor(s / 86400) + "d";
    }
    function activateGroup(g: var): void {
        const first = g.entries[0];
        for (const e of g.entries.slice(1)) dismiss(e);
        activate(first);
    }
    function dismissGroup(g: var): void {
        for (const e of g.entries.slice()) dismiss(e);
    }
    function clear(): void {
        for (const e of all.slice()) dismiss(e);
    }
    // The date menu shows them itself: banners up when it opens step aside.
    Connections {
        target: Ui
        function onPopupChanged() {
            if (Ui.popup !== "dm") return;
            for (const e of root.toasts.slice()) if (!e.critical) root.hide(e);
        }
    }
    function togglePaused(): void {
        paused = !paused;
    }
    function setPaused(on: bool): void {
        paused = on;
    }

    function icon(e: var): var {
        if (!e || !e.n) return { name: "bell", path: "", photo: false };
        if (e.app === "battery") return { name: "battery-warning", path: "", photo: false };
        if (e.n.image !== "") return { name: "", path: e.n.image, photo: true };
        const ic = e.n.appIcon;
        if (ic.startsWith("/") || ic.startsWith("file:")) return { name: "", path: ic, photo: false };
        if (ic !== "") {
            const p = Quickshell.iconPath(ic, true);
            if (p !== "") return { name: "", path: p, photo: false };
        }
        return { name: e.critical ? "warning" : "bell", path: "", photo: false };
    }

    // After a config reload the server still holds what was showing.
    Component.onCompleted: {
        for (const n of server.trackedNotifications.values) arrive(n, false);
    }
}
