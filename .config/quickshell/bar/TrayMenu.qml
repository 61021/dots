import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import qs
import qs.components

// The tray card under the bar's caret: one row per tray app (click opens the
// app, its caret or a right click shows the app's own menu). An app's menu and
// each submenu replace the list, with a way back on top; a long list scrolls
// inside the card.
PopCard {
    id: root

    property real room: 600  // height this screen gives the card
    property var stack: []   // empty = the app list; then an app's menu and each submenu opened from it
    property string app: ""  // whose menu is showing: the way back is labelled with it
    readonly property var handle: stack.length > 0 ? stack[stack.length - 1] : null

    Connections {
        target: Ui
        function onPopupChanged() { if (Ui.popup === "tray") root.stack = []; }
    }
    function openApp(item: var): void {
        app = label(item);
        stack = [item.menu];
    }
    function label(item: var): string {
        return item.title || item.tooltipTitle || item.id;
    }
    // Menu labels mark their access key with an underscore.
    function clean(text: string): string {
        return text.replace(/_(.)/g, "$1");
    }

    QsMenuOpener {
        id: opener
        menu: root.handle
    }

    width: 264
    height: scroll.height + 16
    radius: 20

    Scroller {
        id: scroll
        x: 8
        y: 8
        width: parent.width - 16
        cap: root.room - 16

        Column {
            width: scroll.width
            spacing: 2

            Repeater {
                model: root.stack.length === 0 ? SystemTray.items : null
                MenuRow {
                    id: app
                    required property SystemTrayItem modelData
                    navigable: true
                    iconPath: modelData.icon
                    label: root.label(modelData)
                    submenu: modelData.hasMenu
                    onClicked: {
                        if (modelData.onlyMenu && modelData.hasMenu) root.openApp(modelData);
                        else {
                            Ui.close();
                            modelData.activate();
                        }
                    }
                    // The caret and a right click open the app's own menu.
                    onRightClicked: if (modelData.hasMenu) root.openApp(modelData)
                    MouseArea {
                        visible: app.modelData.hasMenu
                        anchors.right: parent.right
                        width: 36
                        height: parent.height
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.openApp(app.modelData)
                    }
                }
            }
            MenuRow {
                visible: root.stack.length > 0
                icon: "caret-left"
                label: root.stack.length === 1 ? root.app : "Back"
                onClicked: root.stack = root.stack.slice(0, -1)
            }
            Repeater {
                model: opener.children
                Item {
                    id: entry
                    required property var modelData
                    width: scroll.width
                    height: modelData.isSeparator ? 7 : 36

                    Sep { visible: entry.modelData.isSeparator }
                    MenuRow {
                        visible: !entry.modelData.isSeparator
                        navigable: visible && entry.modelData.enabled
                        enabled: entry.modelData.enabled
                        opacity: entry.modelData.enabled ? 1 : 0.4
                        iconPath: entry.modelData.icon
                        label: root.clean(entry.modelData.text)
                        submenu: entry.modelData.hasChildren
                        checkable: entry.modelData.buttonType !== QsMenuButtonType.None
                        picked: entry.modelData.buttonType !== QsMenuButtonType.None && entry.modelData.checkState === Qt.Checked
                        onClicked: {
                            if (entry.modelData.hasChildren) root.stack = root.stack.concat([entry.modelData]);
                            else {
                                entry.modelData.triggered();
                                Ui.close();
                            }
                        }
                    }
                }
            }
        }
    }
}
