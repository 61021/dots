import QtQuick
import Quickshell
import qs
import qs.components
import qs.services

// Settings (Super+I, `kw settings [PAGE]`): a window like GNOME's, pages on the left, cards of rows on the right.
LazyLoader {
    active: Prefs.shown

    FloatingWindow {
        id: win
        title: "Settings"
        implicitWidth: 980
        implicitHeight: 700
        minimumSize: Qt.size(720, 480)
        color: Theme.bg0
        onVisibleChanged: if (!visible) Prefs.shown = false

        // Wi-Fi and Bluetooth scan only while their page is up.
        readonly property bool wifi: Prefs.page === "wifi" && Prefs.sub === ""
        readonly property bool bt: Prefs.page === "bt"
        onWifiChanged: Net.scanning(wifi)
        onBtChanged: Bt.scanning(bt)
        Component.onCompleted: {
            if (wifi) Net.scanning(true);
            if (bt) Bt.scanning(true);
            Sys.refresh("eye");
            Sys.readBrightness();
        }
        Component.onDestruction: {
            if (wifi) Net.scanning(false);
            if (bt) Bt.scanning(false);
        }
        Connections {
            // Quick settings stops the scan when its own menu folds.
            target: Ui
            function onViewChanged() {
                if (Ui.view !== "") return;
                if (win.wifi) Net.scanning(true);
                if (win.bt) Bt.scanning(true);
            }
        }

        Item {
            id: stage
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: {
                if (Prefs.menu) Prefs.menu = null;
                else if (Prefs.trial) Prefs.revert();
                else if (search.text !== "") search.text = "";
                else if (Prefs.sub !== "") Prefs.sub = "";
                else Prefs.shown = false;
            }
            Keys.onPressed: event => {
                if (event.modifiers === Qt.ControlModifier && event.key === Qt.Key_F) search.forceActiveFocus();
                else if (event.modifiers === Qt.ControlModifier && (event.key === Qt.Key_W || event.key === Qt.Key_Q)) Prefs.shown = false;
                // Typing anywhere searches.
                else if (!event.modifiers && /^[\p{L}\p{N}]$/u.test(event.text)) {
                    search.forceActiveFocus();
                    search.text += event.text;
                } else return;
                event.accepted = true;
            }

            // Sidebar
            Rectangle {
                id: side
                width: 248
                height: parent.height
                color: "#0f0f0f"

                DragHandler { target: null; onActiveChanged: if (active) win.startSystemMove() }

                Rectangle {
                    x: 12; y: 12
                    width: parent.width - 24
                    height: 36
                    radius: 11
                    color: Theme.bg1
                    border.width: 1
                    border.color: search.activeFocus ? Theme.alpha(Theme.accent, 0.5) : "transparent"
                    Icon { x: 12; anchors.verticalCenter: parent.verticalCenter; name: "magnifying-glass"; size: 15; opacity: 0.6 }
                    TextInput {
                        id: search
                        anchors.fill: parent
                        anchors.leftMargin: 36
                        anchors.rightMargin: 10
                        verticalAlignment: TextInput.AlignVCenter
                        activeFocusOnTab: true
                        color: Theme.fgHi
                        selectionColor: Theme.alpha(Theme.accent, 0.3)
                        font.family: Theme.font
                        font.pixelSize: 13
                        renderType: Text.NativeRendering
                        clip: true
                        property int at: 0
                        onTextChanged: at = 0
                        Keys.onDownPressed: at = Math.min(at + 1, side.hits.length - 1)
                        Keys.onUpPressed: at = Math.max(at - 1, 0)
                        onAccepted: if (side.hits[at]) side.pick(side.hits[at])
                    }
                    T { anchors.fill: search; visible: search.text === ""; text: "Search"; color: Theme.fg1 }
                    IBeam { anchors.fill: search }
                }

                readonly property var hits: {
                    const q = search.text.trim().toLowerCase();
                    if (q === "") return [];
                    const found = [];
                    for (const p of Prefs.pages) if (p.name.toLowerCase().includes(q)) found.push({ page: p.id, sub: "", name: p.name, where: "", icon: p.icon });
                    for (const [page, name, words, sub] of Prefs.index) {
                        const p = Prefs.pages.find(x => x.id === page);
                        if (name.toLowerCase().includes(q) || (words ?? "").includes(q)) found.push({ page: page, sub: sub ?? "", name: name, where: p.name, icon: p.icon });
                    }
                    return found.slice(0, 12);
                }
                function pick(hit: var): void {
                    Prefs.go(hit.page, hit.sub);
                    search.text = "";
                    stage.forceActiveFocus();
                }

                Flickable {
                    y: 60
                    width: parent.width
                    height: parent.height - y
                    contentHeight: menuCol.implicitHeight + 12
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: menuCol
                        x: 12
                        width: parent.width - 24
                        spacing: 2
                        Repeater {
                            model: search.text.trim() === "" ? Prefs.pages : side.hits
                            Column {
                                id: slot
                                required property var modelData
                                required property int index
                                readonly property bool hit: modelData.page !== undefined
                                readonly property bool picked: hit ? index === search.at : modelData.id === Prefs.page
                                width: menuCol.width
                                Item { width: 1; height: 17; visible: slot.modelData.gap === true
                                    Rectangle { y: 7; x: 8; width: menuCol.width - 16; height: 1; color: Theme.borderSoft } }
                                Btn {
                                    width: parent.width
                                    height: slot.modelData.where ? 48 : 40
                                    radius: 10
                                    base: slot.picked ? Theme.bg2 : "transparent"
                                    activeFocusOnTab: true
                                    onClicked: {
                                        if (slot.hit) side.pick(slot.modelData);
                                        else { Prefs.go(slot.modelData.id, ""); stage.forceActiveFocus(); }
                                    }
                                    Icon { x: 12; anchors.verticalCenter: parent.verticalCenter; name: slot.modelData.icon; size: 17 }
                                    Column {
                                        x: 42
                                        width: parent.width - 52
                                        anchors.verticalCenter: parent.verticalCenter
                                        T { width: parent.width; text: slot.modelData.name; font.pixelSize: 14; color: slot.picked ? Theme.fgHi : Theme.fg0 }
                                        T { width: parent.width; visible: text !== ""; text: slot.modelData.where ?? ""; font.pixelSize: 11; color: Theme.fg1 }
                                    }
                                    Rectangle { anchors.fill: parent; radius: 10; color: "transparent"; border.width: 2; border.color: Theme.alpha(Theme.accent, 0.75); visible: parent.activeFocus }
                                }
                            }
                        }
                        T {
                            visible: search.text.trim() !== "" && side.hits.length === 0
                            width: parent.width
                            topPadding: 12
                            horizontalAlignment: Text.AlignHCenter
                            text: "Nothing found"
                            color: Theme.fg1
                        }
                    }
                }
            }

            // Page
            Item {
                anchors.left: side.right
                anchors.right: parent.right
                height: parent.height

                Item {
                    id: bar
                    width: parent.width
                    height: 60
                    DragHandler { target: null; onActiveChanged: if (active) win.startSystemMove() }
                    T { anchors.centerIn: parent; text: Prefs.title; font.pixelSize: 15; font.styleName: "SemiBold"; color: Theme.fgHi }
                    IconBtn {
                        x: 14
                        anchors.verticalCenter: parent.verticalCenter
                        width: 34; height: 34; radius: 10
                        visible: Prefs.sub !== ""
                        icon: "caret-left"
                        tip: "Back · Esc"
                        onClicked: Prefs.sub = ""
                    }
                    IconBtn {
                        anchors.right: parent.right
                        anchors.rightMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        width: 34; height: 34; radius: 10
                        icon: "x"
                        tip: "Close · Esc"
                        onClicked: Prefs.shown = false
                    }
                }
                Flickable {
                    id: flick
                    y: bar.height
                    width: parent.width
                    height: parent.height - y
                    contentHeight: page.implicitHeight + 40
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    onContentYChanged: Prefs.menu = null
                    Connections {
                        target: Prefs
                        function onPageChanged() { flick.contentY = 0; }
                        function onSubChanged() { flick.contentY = 0; }
                    }
                    Loader {
                        id: page
                        x: Math.round((parent.width - width) / 2)
                        y: 6
                        width: Math.min(640, flick.width - 48)
                        sourceComponent: {
                            switch (Prefs.sub || Prefs.page) {
                            case "saved": return savedPage;
                            case "layouts": return layoutsPage;
                            case "shortcuts": return shortcutsPage;
                            case "zones": return zonesPage;
                            case "network": return networkPage;
                            case "bt": return btPage;
                            case "display": return displayPage;
                            case "audio": return audioPage;
                            case "power": return powerPage;
                            case "appearance": return appearancePage;
                            case "notifications": return notificationsPage;
                            case "apps": return appsPage;
                            case "mouse": return mousePage;
                            case "keyboard": return keyboardPage;
                            case "phone": return phonePage;
                            case "system": return systemPage;
                            default: return wifiPage;
                            }
                        }
                    }
                    Component { id: wifiPage; WifiPage {} }
                    Component { id: savedPage; SavedPage {} }
                    Component { id: networkPage; NetworkPage {} }
                    Component { id: btPage; BtPage {} }
                    Component { id: displayPage; DisplayPage {} }
                    Component { id: audioPage; AudioPage {} }
                    Component { id: powerPage; PowerPage {} }
                    Component { id: appearancePage; AppearancePage {} }
                    Component { id: notificationsPage; NotificationsPage {} }
                    Component { id: appsPage; AppsPage {} }
                    Component { id: mousePage; MousePage {} }
                    Component { id: keyboardPage; KeyboardPage {} }
                    Component { id: layoutsPage; ListPage {
                        items: (Prefs.data.keyboard?.names ?? []).filter(n => !(Prefs.data.keyboard?.layouts ?? []).includes(n.id))
                        onChosen: id => {
                            Prefs.setLayouts(Prefs.data.keyboard.layouts.concat([id]));
                            Prefs.sub = "";
                        }
                    } }
                    Component { id: zonesPage; ListPage {
                        items: (Prefs.data.zones?.zones ?? []).map(z => ({ id: z, name: z.replace(/_/g, " ").split("/").reverse().join(", ") }))
                        current: Prefs.data.system?.zone ?? ""
                        onChosen: id => {
                            Prefs.act("timezone", id);
                            Prefs.sub = "";
                        }
                    } }
                    Component { id: shortcutsPage; ShortcutsPage {} }
                    Component { id: phonePage; PhonePage {} }
                    Component { id: systemPage; SystemPage {} }
                }
                Rectangle {
                    visible: flick.contentHeight > flick.height + 1
                    anchors.right: parent.right
                    anchors.rightMargin: 4
                    y: flick.y + flick.visibleArea.yPosition * flick.height
                    width: 5
                    height: Math.max(28, flick.visibleArea.heightRatio * flick.height)
                    radius: 2.5
                    color: Qt.rgba(1, 1, 1, flick.moving ? 0.3 : 0.16)
                }
            }

            Dropdown { anchors.fill: parent }

            // Quick settings' small corner light; windowrules.lua turns Hyprland's longer one off here.
            Rim { z: 1; radius: 18; tight: 14 }

            // The line that says what went wrong, or what just happened.
            Rectangle {
                readonly property string line: Prefs.message || Center.feedback
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.horizontalCenterOffset: side.width / 2
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 20
                visible: line !== ""
                width: Math.min(said.implicitWidth + 36, parent.width - side.width - 48)
                height: 42
                radius: 12
                color: Theme.bg2
                T { id: said; anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - 30); text: parent.line; color: (Prefs.message ? Prefs.failed : Center.failed) ? Theme.error : Theme.fgHi }
            }

            Rectangle {
                anchors.fill: parent
                visible: Prefs.trial !== null
                color: Qt.rgba(0, 0, 0, 0.6)
                MouseArea { anchors.fill: parent; visible: Prefs.trial !== null }
                Rectangle {
                    anchors.centerIn: parent
                    width: 380
                    height: ask.implicitHeight + 48
                    radius: 18
                    color: Theme.bg1
                    border.width: 1
                    border.color: Theme.borderSoft
                    Column {
                        id: ask
                        x: 24; y: 24
                        width: parent.width - 48
                        spacing: 8
                        T { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Keep these display settings?"; font.pixelSize: 16; font.styleName: "SemiBold"; color: Theme.fgHi }
                        T { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Going back in " + (Prefs.trial?.left ?? 0) + (Prefs.trial?.left === 1 ? " second" : " seconds"); color: Theme.fg1; tnum: true }
                        Item { width: 1; height: 8 }
                        Row {
                            width: parent.width
                            spacing: 10
                            SBtn { width: (parent.width - 10) / 2; height: 38; text: "Go back"; onClicked: Prefs.revert() }
                            SBtn { width: (parent.width - 10) / 2; height: 38; text: "Keep"; strong: true; onClicked: Prefs.keep() }
                        }
                    }
                }
            }
        }
    }
}
