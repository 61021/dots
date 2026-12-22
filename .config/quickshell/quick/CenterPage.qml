import QtQuick
import Quickshell
import qs
import qs.components
import qs.services

MenuCard {
    id: root
    required property string page
    property string monitor: ""
    readonly property var info: Center.data
    readonly property var prefs: Center.prefs
    readonly property var display: Center.displays.find(item => item.name === monitor) ?? (Center.panel?.enabled ? Center.panel : Center.external ?? Center.panel)
    readonly property var entries: rows(page)
    function launch(command: var): void { Ui.close(); Quickshell.execDetached(command); }
    function rows(section: string): var {
        const result = [];
        function heading(title) { result.push({heading: title}); }
        function row(label, sub, run, picked, more) { result.push({label, sub, run, picked, more}); }
        function choices(labels, current, run) { result.push({labels, current, run}); }
        function option(title, key, hint) { row(title, hint || "", () => prefs[key] = !prefs[key], prefs[key]); }
        function power() {
            heading(Center.profile + "  ·  " + Center.reason);
            choices(["Power saver", "Balanced", "Performance"], ["power-saver", "balanced", "performance"].indexOf(Power.profile), index => {
                if (index === 2 && !info.strong) Center.flash("Performance needs full-power AC", true);
                else Power.setProfile(["power-saver", "balanced", "performance"][index]);
            });
        }
        function presets() {
            heading("EasyEffects · output preset");
            choices(["Music", "Movies", "Gaming", "Calls"], -1, index => Center.act("preset", ["Music", "Movie", "Game", "Calls"][index]));
            row("Open EasyEffects", "", () => launch(["easyeffects"]), undefined, true);
        }
        switch (section) {
        case "dnd": {
            row("Do not disturb", Center.dnd + " · critical alerts still appear", () => Notifs.togglePaused(), Notifs.paused);
            choices(Center.playing ? ["30 min", "60 min", "This game"] : ["30 min", "60 min"], Notifs.deadline === -2 ? 2 : -1, index => Notifs.pauseUntil(index === 2 ? -2 : Date.now() + (index + 1) * 1800000));
            row("Group by application", "Click a stack to expand it", () => Notifs.toggleGroup(), Notifs.grouped);
            option("Pause during games", "gameDnd");
            heading("Banners by app · checked means allowed");
            const apps = Array.from(new Set(Array.from(Notifs.mutedApps).concat(Notifs.all.map(item => item.app))));
            if (!apps.length) row("No recent apps", "Apps appear here when a notification arrives");
            for (const app of apps) row(app || "Unknown app", "", () => Notifs.mute(app), !Notifs.mutedApps.includes(app));
            break;
        }
        case "display":
            if (Center.displays.length > 1) for (const screen of Center.displays) row(screen.name, screen.enabled ? screen.mode + " · " + screen.hdr : "Disabled", () => monitor = screen.name, display?.name === screen.name);
            if (Center.external) {
                heading("Arrangement · follows display audio");
                choices(["Laptop", "Extend", "Mirror", "TV only"], -1, index => Center.act("display", ["laptop", "extend", "mirror", "external"][index]));
                if (Center.external.enabled) row("External HDR", Center.external.hdr, () => Center.act("mode", Center.external.name, Center.external.hdr === "hdr" ? "srgb" : "hdr"), Center.external.hdr === "hdr");
            }
            if (display?.enabled) {
                heading("Resolution and refresh rate" + (Center.displays.length > 1 ? " · " + display.name : ""));
                // Only the sizes worth picking: full HD and up (a 2880×1800 panel lists a dozen smaller ones).
                for (const mode of display.modes.filter(item => parseInt(item) >= 1920)) {
                    const label = mode.replace("x", "×").replace("@", " · ").replace(/\.00Hz$/, " Hz");
                    row(label, "", () => Center.act("mode", display.name, mode), label === display.mode);
                }
            }
            break;
        case "audio":
            if (Center.headset) heading(Center.device(Center.headset));
            if (Center.output) {
                row("Prefer " + Center.currentAudio, "When reconnected without an external display", () => prefs.output = prefs.output === Center.output.name ? "" : Center.output.name, prefs.output === Center.output.name);
                row("Test output", Center.currentAudio, () => Quickshell.execDetached(["pw-play", "--target", Center.output.name, "/usr/share/sounds/alsa/Front_Center.wav"]));
            }
            if (prefs.output && prefs.output !== Center.output?.name) row("Forget preferred output", prefs.output, () => prefs.output = "");
            presets();
            break;
        case "battery": {
            const health = Power.health || info.health;
            const details = [health ? "Health " + health + "%" : "", Center.temperature("BAT1", "Battery")];
            row(Power.label + " · " + Power.status, details.filter(Boolean).join("  ·  "));
            heading("Charge limit · " + Power.limit + "%");
            choices(["60%", "80%", "100%"], [60, 80, 100].indexOf(Power.limit), index => Center.act("limit", [60, 80, 100][index]));
            row("Charge to 100% once", "", () => Center.act("limit", "once"));
            power();
            if (Center.panel?.enabled) {
                heading(Center.panel.mode);
                const modes = Center.panel.modes.filter(item => /^2880x1800@(60|120)\.00Hz$/.test(item)).reverse();
                if (modes.length) choices(modes.map(item => item.split("@")[1].replace(".00Hz", " Hz")), modes.findIndex(item => Center.panel.mode.endsWith(item.split("@")[1].replace(".00Hz", " Hz"))), index => Center.act("mode", Center.panel.name, modes[index]));
            }
            break;
        }
        case "phone":
            row(Sys.phone.connected ? Sys.phoneLine : "Phone disconnected", Sys.phone.syncing ? "Syncing" : Sys.phone.synced ? "Syncthing connected" : "Sync unavailable");
            row("Open phone files", "", () => launch([Center.home + "/.local/bin/phone", "open"]));
            row("Mirror with scrcpy", "Requires an authorized ADB connection", () => launch(["scrcpy"]));
            row("Ring phone", "KDE Connect", () => Quickshell.execDetached([Center.home + "/.local/bin/phone", "ring"]));
            break;
        case "caffeine":
            if (Center.remaining) row("Stop staying awake", Center.remaining + " min remaining", () => Center.act("caffeine", 0));
            else {
                heading("Prevent idle sleep and automatic lock");
                choices(["15 min", "30 min", "1 hour", "2 hours"], -1, index => Center.act("caffeine", [15, 30, 60, 120][index]));
            }
            break;
        case "capture":
            choices(["Region", "Window", "Screen"], -1, index => Center.capture(["region", "window", "output"][index]));
            row(info.recording ? "Stop recording" : "Record screen…", "Choose a source · WebM without audio", () => { Center.act("record", info.recording ? "stop" : "start"); Ui.close(); }, !!info.recording);
            row("Open screenshots", "", () => launch(["xdg-open", Center.home + "/stuff/screenshots"]));
            break;
        case "clipboard":
            row("Open clipboard picker", "Super+V · pinned items and history", () => launch([Center.home + "/.config/hypr/scripts/clipboard-picker.sh"]));
            row("Pause clipboard history", "Skip new items for this login · existing history stays", () => Center.act("private", info.private ? "off" : "on"), !!info.private);
            break;
        }
        return result;
    }

    Repeater {
        model: root.entries.length
        delegate: Column {
            id: entry
            required property int index
            readonly property var item: root.entries[index] ?? ({})
            width: parent.width
            Caption { visible: !!entry.item.heading; text: entry.item.heading || "" }
            MenuRow {
                visible: !!entry.item.label
                label: entry.item.label || ""
                sub: entry.item.sub || ""
                enabled: !!entry.item.run
                navigable: enabled
                picked: !!entry.item.picked
                checkable: entry.item.picked !== undefined
                submenu: !!entry.item.more
                onClicked: if (entry.item.run) entry.item.run()
            }
            Row {
                width: parent.width
                spacing: 4
                visible: !!entry.item.labels
                Repeater {
                    model: entry.item.labels?.length ?? 0
                    delegate: Btn {
                        id: choice
                        required property int index
                        readonly property bool selected: entry.item.current === index
                        width: (entry.width + 4) / (entry.item.labels?.length || 1) - 4
                        height: 36
                        base: selected ? Theme.alpha(Theme.success, 0.13) : Theme.bg2
                        onClicked: entry.item.run(index)
                        T {
                            anchors.centerIn: parent
                            text: entry.item.labels?.[choice.index] || ""
                            font.pixelSize: 12
                            color: choice.selected ? Theme.success : Theme.fg0
                        }
                    }
                }
            }
        }
    }
}
