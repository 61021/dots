//@ pragma UseQApplication

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs
import qs.auth
import qs.bar
import qs.desk
import qs.keys
import qs.lock
import qs.notify
import qs.osk
import qs.pad
import qs.services
import qs.settings
import qs.shot

ShellRoot {
    Variants {
        model: Quickshell.screens
        Desktop {}
    }
    Variants {
        model: Quickshell.screens
        Bar {}
    }
    Menus {}
    Keys {}
    Toasts {}
    AuthPrompt {}
    Osk {}
    PadMenu {}
    Lock {
        id: lockScreen
    }
    Shot {
        id: shotWindow
    }
    Hooks {}
    SettingsWindow {}

    // scripts/kw <function> [args]
    IpcHandler {
        target: "kw"
        function settings(): void { Prefs.open(Prefs.page); }
        function overlay(): void { Ui.toggle("overlay"); }
        function section(name: string): void { Prefs.open(name); }
        function toggle(what: string): void { Ui.toggle(what); }
        function view(name: string): void { Ui.toggleView(name); }
        function close(): void { Ui.close(); }
        // kw lock: ~/.local/bin/kw-lock polls lockState until the compositor reports "secure".
        function lock(): string { lockScreen.lock(); return lockScreen.lockState(); }
        function lockState(): string { return lockScreen.lockState(); }
        function unlock(): void { lockScreen.padUnlock(); }
        function state(): string { return (Ui.popup || "closed") + (Ui.view !== "" ? " " + Ui.view : ""); }
        function set(name: string, value: string): void { Vars.set(name, value); }
        // kw shot edit|quick|close: pick on a still of the screen, with or without the markup step.
        function shot(mode: string): void { if (mode === "close") shotWindow.close(); else shotWindow.open(mode === "quick"); }
        function shotState(): string { return shotWindow.state(); }
        function refresh(name: string): void { Sys.refresh(name); }
        // kw dnd on|off|toggle|get: banners paused or not; prints the state.
        function dnd(action: string): string {
            if (action === "on" || action === "off") Notifs.setPaused(action === "on");
            else if (action === "toggle") Notifs.togglePaused();
            else if (action === "30" || action === "60") Notifs.pauseUntil(Date.now() + Number(action) * 60000);
            else if (action === "game" && Center.playing) Notifs.pauseUntil(-2);
            return Notifs.paused ? "on" : "off";
        }
    }

    GlobalShortcut { appid: "kw"; name: "settings"; description: "Settings"; onPressed: Prefs.toggle() }
    GlobalShortcut { appid: "kw"; name: "overlay"; description: "Game overlay"; onPressed: Ui.toggle("overlay") }
    GlobalShortcut { appid: "kw"; name: "quicksettings"; description: "Quick settings"; onPressed: Ui.toggle("qs") }
    GlobalShortcut { appid: "kw"; name: "datemenu"; description: "Calendar and notifications"; onPressed: Ui.toggle("dm") }
    GlobalShortcut { appid: "kw"; name: "wifi"; description: "Wi-Fi menu"; onPressed: Ui.toggleView("wifi") }
    GlobalShortcut { appid: "kw"; name: "bluetooth"; description: "Bluetooth menu"; onPressed: Ui.toggleView("bt") }
    GlobalShortcut { appid: "kw"; name: "launcher"; description: "App launcher"; onPressed: Ui.toggle("run") }
    GlobalShortcut { appid: "kw"; name: "shot"; description: "Screenshot"; onPressed: shotWindow.open(false) }
    GlobalShortcut { appid: "kw"; name: "shotquick"; description: "Quick screenshot"; onPressed: shotWindow.open(true) }
    GlobalShortcut { appid: "kw"; name: "keys"; description: "Show keybinds"; onPressed: Ui.toggle("keys") }
}
