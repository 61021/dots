import QtQuick
import Quickshell
import qs
import qs.components

// A tray icon's own menu, drawn as one of the shell's cards under the icon
// instead of the toolkit's default menu. A submenu replaces the list, with a
// way back on top; a long menu scrolls inside the card.
PopCard {
    id: root

    property real room: 600  // height this screen gives the card
    property var stack: []   // the icon's menu, then each submenu opened from it
    readonly property var handle: stack.length > 0 ? stack[stack.length - 1] : null

    Connections {
        target: Ui
        function onTrayItemChanged() { root.reset(); }
        function onPopupChanged() { if (Ui.popup === "tray") root.reset(); }
    }
    function reset(): void {
        stack = Ui.trayItem && Ui.trayItem.hasMenu ? [Ui.trayItem.menu] : [];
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
    radius: 16

    Scroller {
        id: scroll
        x: 8
        y: 8
        width: parent.width - 16
        cap: root.room - 16

        Column {
            width: scroll.width
            spacing: 2

            MenuRow {
                visible: root.stack.length > 1
                icon: "caret-left"
                label: "Back"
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
