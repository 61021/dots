import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.bar
import qs.components
import qs.quick
import qs.date
import qs.launcher
import qs.services

// The surface the menus live in: everything under the bar on the monitor that
// had focus. It maps only while a menu is open; its clear part closes the menu
// on a click, and Escape folds an open submenu first, then closes. The surface
// never resizes, so a card can grow and fold smoothly inside it.
PanelWindow {
    id: win

    readonly property bool want: ["qs", "dm", "tray", "run", "settings"].includes(Ui.popup)
    property bool mapped: false
    // Closing is instant: the layer goes the moment nothing is open.
    onWantChanged: {
        mapped = want;
        // At once, not deferred: a menu that opens straight onto a field
        // (the VPN code) takes the focus after this, and must keep it.
        if (want) keys.forceActiveFocus();
    }

    screen: Ui.screen
    visible: mapped
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "kw-menu"
    // Overlay, not top: a fullscreen window covers the top layer, and a menu
    // opened there would hold the keyboard without being seen.
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: want ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // One still of the screen, taken as Quick settings opens, for its glass to look through.
    // Drawn through a one-pixel hole: a view nothing draws never gets its picture.
    Item {
        width: 1
        height: 1
        clip: true
        ScreencopyView {
            id: shot
            width: win.screen?.width ?? 0
            height: win.screen?.height ?? 0
            captureSource: win.mapped && (Ui.popup === "qs" || qs.visible) ? win.screen : null
            live: false
        }
    }
    // Quick settings opens without its still rather than not at all.
    Timer {
        id: late
        interval: 120
        running: win.mapped && Ui.popup === "qs" && !shot.hasContent
    }
    property bool shotDue: Ui.popup === "qs" && (shot.hasContent || !late.running)
    Backdrop {
        id: behind
        width: shot.width
        height: shot.height
        source: shot
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: Ui.close()
    }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        // A held Escape folds once; it never runs on to close the whole menu.
        Keys.onEscapePressed: event => {
            if (!event.isAutoRepeat) Ui.back();
        }

        Settings {
            id: settings
            anchors.centerIn: parent
            shown: Ui.popup === "settings" && win.backingWindowVisible
        }
        QuickSettings {
            id: qs
            anchors.right: parent.right
            anchors.rightMargin: 18
            y: 6
            room: win.height - 6
            at: Qt.point(x, y + win.screen.height - win.height)
            backdrop: behind
            shown: Ui.popup === "qs" && win.backingWindowVisible && win.shotDue
        }
        DateMenu {
            id: dm
            anchors.horizontalCenter: parent.horizontalCenter
            y: 6
            shown: Ui.popup === "dm" && win.backingWindowVisible
        }
        Launcher {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 6
            shown: Ui.popup === "run" && win.backingWindowVisible
        }
        TrayMenu {
            id: tray
            x: Math.max(18, Math.min(parent.width - width - 18, Ui.trayX - width / 2))
            y: 6
            room: win.height - 18
            shown: Ui.popup === "tray" && win.backingWindowVisible
        }

        // Keyboard: Tab and the arrows walk the open card's controls, Enter
        // and Space press the one in focus (each control handles those itself).
        // The rings go once the pointer really moves (the handler also fires
        // when what is under a still pointer changes, which is not that).
        property point navAt
        HoverHandler {
            id: pointer
            onPointChanged: {
                if (!Ui.keyNav) return;
                const p = point.position;
                if (Math.abs(p.x - keys.navAt.x) + Math.abs(p.y - keys.navAt.y) > 4) Ui.keyNav = false;
            }
        }
        Keys.onPressed: event => {
            let dir = "";
            switch (event.key) {
            case Qt.Key_Tab: dir = event.modifiers & Qt.ShiftModifier ? "prev" : "next"; break;
            case Qt.Key_Backtab: dir = "prev"; break;
            case Qt.Key_Down: dir = "down"; break;
            case Qt.Key_Up: dir = "up"; break;
            case Qt.Key_Left: dir = "left"; break;
            case Qt.Key_Right: dir = "right"; break;
            default: return;
            }
            event.accepted = true;
            keys.move(dir);
        }

        function stops(item: Item, out: var, dimmed: bool): void {
            if (!item.visible || item.opacity === 0) return;
            const dim = dimmed || item.dimmed === true;
            if (item.navigable === true && item.enabled && (!dim || item.navWhenDimmed === true)) {
                const p = item.mapToItem(keys, 0, 0);
                out.push({ item: item, x: p.x, y: p.y, w: item.width, h: item.height, cx: p.x + item.width / 2, cy: p.y + item.height / 2 });
            }
            const kids = item.children;
            for (let i = 0; i < kids.length; i++) stops(kids[i], out, dim);
        }
        function move(dir: string): void {
            const card = Ui.popup === "settings" ? settings : Ui.popup === "qs" ? qs : Ui.popup === "dm" ? dm : tray;
            const list = [];
            stops(card, list, false);
            if (list.length === 0) return;
            // Reading order: rows top to bottom, each left to right.
            list.sort((a, b) => Math.abs(a.cy - b.cy) < 10 ? a.x - b.x : a.cy - b.cy);
            if (!Ui.keyNav) {
                keys.navAt = pointer.point.position;
                Ui.keyNav = true;
            }
            const focused = keys.Window.activeFocusItem;
            const cur = list.find(e => e.item === focused) ?? null;
            let target = null;
            if (cur === null) target = dir === "prev" || dir === "up" ? list[list.length - 1] : list[0];
            else if (dir === "next" || dir === "prev") {
                const i = list.indexOf(cur);
                target = list[(i + (dir === "next" ? 1 : -1) + list.length) % list.length];
            } else {
                const across = dir === "left" || dir === "right";
                const sign = dir === "right" || dir === "down" ? 1 : -1;
                let best = Infinity;
                for (const e of list) {
                    if (e === cur) continue;
                    const dx = e.cx - cur.cx, dy = e.cy - cur.cy;
                    let score;
                    if (across) {
                        if (sign * dx <= 4 || Math.abs(dy) > Math.max(cur.h, e.h) / 2) continue;
                        score = Math.abs(dx);
                    } else {
                        if (sign * dy <= 4) continue;
                        const overlap = Math.min(cur.x + cur.w, e.x + e.w) - Math.max(cur.x, e.x);
                        score = Math.abs(dy) + (overlap > 0 ? 0 : Math.abs(dx));
                    }
                    if (score < best) {
                        best = score;
                        target = e;
                    }
                }
            }
            if (target === null) return;
            target.item.forceActiveFocus();
            // Bring it into view when it sits in a scrolling list.
            for (let p = target.item.parent; p; p = p.parent) {
                if (p.contentY === undefined || p.contentItem === undefined) continue;
                const top = target.item.mapToItem(p.contentItem, 0, 0).y;
                if (top < p.contentY) p.contentY = top;
                else if (top + target.item.height > p.contentY + p.height) p.contentY = top + target.item.height - p.height;
                break;
            }
        }
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 16
        visible: Center.feedback !== "" && (Ui.popup === "settings" || Ui.popup === "qs")
        radius: 12
        width: feedback.implicitWidth + 32
        height: 40
        color: Theme.bg2
        T { id: feedback; anchors.centerIn: parent; text: Center.feedback; color: Center.failed ? Theme.error : Theme.fgHi }
    }

    // A password field took the keyboard; hand it back when it goes.
    Connections {
        target: Net
        function onPromptChanged() {
            if (Net.prompt === "") keys.forceActiveFocus();
        }
    }
}
