pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Wayland
import qs

// The shell is the notification server. A notification shows as a banner
// under the clock, then stays in the date menu's list until it is dismissed
// or its app withdraws it.
//   - No banner while the date menu is open (the list shows it) or while
//     paused; a critical one always shows.
//   - Every banner leaves after a few seconds: hovering holds it, for 20
//     seconds at most. An app's own longer timeout never keeps it up.
//   - Over a fullscreen game or video a banner is one line for 3 seconds
//     (a maximized window is not fullscreen); a critical one stays whole.
//   - A notification carrying a stack tag answers a key press (touchpad,
//     profile...): it replaces the one before it and never reaches the list.
//   - Bluetooth's own toasts are dropped while Quick settings shows the change.
Singleton {
    id: root

    readonly property bool paused: quiet.until !== 0
    readonly property double deadline: quiet.until
    readonly property bool grouped: prefs.grouped
    readonly property var mutedApps: prefs.mutedApps
    property string search: ""
    property var pinned: []
    property var expanded: []
    FileView {
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/kw-dnd.json"
        blockLoading: true
        printErrors: false
        onAdapterUpdated: writeAdapter()
        JsonAdapter { id: quiet; property double until: 0 }
    }
    FileView {
        path: root.home + "/.local/state/kw/notifications.json"
        blockLoading: true
        printErrors: false
        onAdapterUpdated: writeAdapter()
        JsonAdapter {
            id: prefs
            property bool grouped: true
            property list<string> mutedApps: []
        }
    }
    Timer {
        running: root.deadline > 0
        interval: 1000
        repeat: true
        onTriggered: if (Date.now() >= root.deadline) root.setPaused(false)
    }
    function toggleGroup(): void { prefs.grouped = !prefs.grouped; }
    function change(list: var, key: string): var {
        return list.includes(key) ? list.filter(item => item !== key) : Array.from(list).concat([key]);
    }
    function mute(app: string): void { prefs.mutedApps = change(prefs.mutedApps, app); }
    function pin(app: string): void { pinned = change(pinned, app); }
    function expand(app: string): void { expanded = change(expanded, app); }
    function pauseUntil(value: double): void { quiet.until = value; }
    property var all: []      // entries the list keeps, newest first
    property var toasts: []   // entries showing as banners, oldest first
    property var screen: null
    property int minute: 0    // bumps so ages refresh

    readonly property string home: Quickshell.env("HOME")
    // Hyprland reports true fullscreen only (Super+F's maximize says maximized).
    readonly property bool fullscreen: ToplevelManager.activeToplevel?.fullscreen ?? false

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
            property int left: 5000
            property bool compact: false
            property bool hovered: false
            readonly property string app: n ? n.appName : ""
            readonly property string summary: n ? root.plain(n.summary) : ""
            readonly property string body: n ? root.plain(n.body) : ""
            readonly property bool critical: n ? n.urgency === NotificationUrgency.Critical : false
            readonly property var actions: n ? root.actionsFor(n, app, summary) : []
        }
    }

    // Bodies arrive as loose markup from some apps: keep the words.
    function plain(text: string): string {
        return text.replace(/<[^>]*>/g, " ").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, '"').replace(/&apos;/g, "'").replace(/&amp;/g, "&").replace(/\s+/g, " ").trim();
    }

    // A reload hands kept notifications back as new ones: list them again, never re-banner them. Ids only
    // grow, so the highest one already seen survives the reload and marks them.
    PersistentProperties {
        id: seen
        reloadableId: "kw-notifs-seen"
        property int last: 0
        property string times: "{}"   // id -> arrival, so ages survive the reload too
        onReloaded: {
            const kept = JSON.parse(times);
            for (const e of root.all) if (e.n && kept[e.n.id]) e.at = kept[e.n.id];
        }
    }
    function arrivedAt(id: int): double {
        const kept = JSON.parse(seen.times);
        if (!kept[id]) {
            kept[id] = Date.now();
            seen.times = JSON.stringify(kept);
        }
        return kept[id];
    }
    function forget(id: int): void {
        const kept = JSON.parse(seen.times);
        delete kept[id];
        seen.times = JSON.stringify(kept);
    }
    property var handled: ({})
    function arrive(n: var, fresh: bool): void {
        if (handled[n.id]) return;
        handled[n.id] = true;
        if (n.id <= seen.last) fresh = false;
        else seen.last = n.id;
        const tag = String(n.hints["x-dunst-stack-tag"] ?? n.hints["x-canonical-private-synchronous"] ?? "");
        const critical = n.urgency === NotificationUrgency.Critical;
        if (fresh && Ui.popup === "qs" && n.appName === "blueman") return;   // left untracked: the server drops it
        n.tracked = true;

        // expireTimeout is in milliseconds; an app may shorten a banner, never lengthen it.
        const compact = fullscreen && !critical;
        const ours = compact ? 3000 : critical ? 10000 : n.urgency === NotificationUrgency.Low ? 4000 : 5000;
        const span = n.expireTimeout > 0 ? Math.min(Math.round(n.expireTimeout), ours) : ours;
        const entry = entryType.createObject(root, { n: n, at: arrivedAt(n.id), tag: tag, keep: tag === "" && !n.transient, left: span, compact: compact });
        const id = n.id;
        n.closed.connect(() => { root.forget(id); root.drop(entry); });

        if (tag !== "")
            for (const old of toasts.concat(all))
                if (old.tag === tag && old.n) old.n.expire();

        if (entry.keep) {
            all = [entry].concat(all);
            // The list is a tray, not an archive.
            while (all.length > 60) all[all.length - 1].n.dismiss();
        }
        if (!fresh) return;

        if (!critical && (paused || prefs.mutedApps.includes(entry.app) || Ui.popup === "dm")) {
            if (!entry.keep) n.expire();
            return;
        }
        if (toasts.length === 0) screen = Hypr.focusedScreen();
        toasts = toasts.concat([entry]);
        if (toasts.length > 4) hide(toasts[0]);
        hooks(entry);
    }

    // kw-notif-sound picks the sound, kw-slash flashes the lid bar; both read
    // the NOTIF_* variables set here.
    function hooks(e: var): void {
        const env = {
            NOTIF_APP: e.app,
            NOTIF_SUMMARY: e.summary,
            NOTIF_BODY: e.body,
            NOTIF_URGENCY: e.critical ? "CRITICAL" : e.n.urgency === NotificationUrgency.Low ? "LOW" : "NORMAL",
            NOTIF_TAG: e.tag
        };
        // Silent over a fullscreen game or video; a critical one still sounds.
        if (!e.compact) Quickshell.execDetached({ command: [home + "/.local/bin/kw-notif-sound"], environment: env });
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
    function actionsFor(notification: var, app: string, summary: string): var {
        const actions = notification.actions.filter(item => item.identifier !== "default");
        const routes = [
            [/backup|back up|restic/i, "backup", "Backup status"],
            [/screenshot|hyprshot|KW Capture/i, "capture", "Captures"],
            [/controller|gamepad|dualshock/i, "controller", "Controller"],
            [/game mode|steam/i, "game", "Game profiles"],
            [/hotspot|metered|torrent|downloads/i, "downloads", "Downloads"],
            [/headset|headphones|audio|speaker/i, "audio", "Audio"],
            [/thermal|temperature|overheat/i, "performance", "Sensors"],
            [/update|reboot|package/i, "maintenance", "Maintenance"],
            [/battery|charging|power profile/i, "battery", "Battery"]
        ];
        const route = routes.find(item => item[0].test(app + " " + summary));
        if (route && Center.sections.includes(route[1]) && actions.length < 3) actions.push({section: route[1], text: route[2]});
        return actions;
    }
    function invoke(e: var, action: var): void {
        if (action.section) {
            if (toasts.includes(e)) hide(e);
            Center.open(action.section);
            return;
        }
        action.invoke();
        dismiss(e);
    }

    Timer {
        interval: 200
        repeat: true
        running: root.toasts.length > 0
        onTriggered: {
            for (const e of root.toasts) {
                if (e.hovered && Date.now() - e.at < 20000) continue;
                e.left -= interval;
                if (e.left <= 0) root.hide(e);
            }
        }
    }

    readonly property var hist: {
        const seen = new Map(), out = [];
        const query = search.trim().toLowerCase();
        for (const e of all) {
            if (query && ![e.app, e.summary, e.body].some(value => value.toLowerCase().includes(query))) continue;
            if (!e.n) continue;
            const key = grouped && !expanded.includes(e.app) ? e.app : e.app + "\u001f" + e.n.id;
            if (seen.has(key)) seen.get(key).entries.push(e);
            else {
                const group = { key: key, entries: [e] };
                seen.set(key, group);
                out.push(group);
            }
        }
        return out.sort((first, second) => Number(pinned.includes(second.entries[0].app)) - Number(pinned.includes(first.entries[0].app)));
    }
    function age(at: double): string {
        minute;
        const s = Math.floor((Date.now() - at) / 1000);
        return s < 60 ? "now" : s < 3600 ? Math.floor(s / 60) + "m" : s < 86400 ? Math.floor(s / 3600) + "h" : Math.floor(s / 86400) + "d";
    }
    function activateGroup(g: var): void {
        const first = g.entries[0];
        if (g.entries.length > 1) { expand(first.app); return; }
        activate(first);
    }
    function dismissGroup(g: var): void {
        for (const e of g.entries.slice()) dismiss(e);
    }
    function clear(): void {
        for (const group of hist.slice()) if (!pinned.includes(group.entries[0].app)) dismissGroup(group);
    }
    // The date menu shows them itself: banners up when it opens step aside.
    Connections {
        target: Ui
        function onPopupChanged() {
            if (Ui.popup !== "dm") { root.search = ""; root.expanded = []; return; }
            for (const e of root.toasts.slice()) if (!e.critical) root.hide(e);
        }
    }
    function togglePaused(): void {
        setPaused(!paused);
    }
    function setPaused(on: bool): void {
        quiet.until = on ? -1 : 0;
    }

    function icon(e: var): var {
        if (!e || !e.n) return { name: "bell", path: "", photo: false };
        if (e.app === "battery") return { name: "battery-warning", path: "", photo: false };
        // `notify-send -i <name>` arrives as a theme icon here; one the theme lacks
        // would draw Qt's missing-image square, so it falls through to the app icon.
        const img = e.n.image;
        if (img.startsWith("image://icon/")) {
            const p = Quickshell.iconPath(img.slice(13), true);
            if (p !== "") return { name: "", path: p, photo: false };
        } else if (img !== "") return { name: "", path: img, photo: true };
        const ic = e.n.appIcon;
        if (ic.startsWith("/") || ic.startsWith("file:")) return { name: "", path: ic, photo: false };
        if (ic !== "") {
            const p = Quickshell.iconPath(ic, true);
            if (p !== "") return { name: "", path: p, photo: false };
        }
        return { name: e.critical ? "warning" : "bell", path: "", photo: false };
    }

    // On the charger a low-battery alert is old news.
    function clearLowBattery(): void {
        if (!Power.plugged) return;
        for (const e of all.concat(toasts))
            if (e.n && e.app === "battery" && /low|critical/i.test(e.summary)) e.n.expire();
    }
    Connections {
        target: Power
        function onPluggedChanged() { root.clearLowBattery(); }
    }

    // After a config reload the server still holds what was showing.
    Component.onCompleted: {
        for (const n of server.trackedNotifications.values) arrive(n, false);
        clearLowBattery();
    }
}
