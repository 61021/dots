import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// The controller's on-screen keyboard. kw-pad-desktop owns the layout, the selected key and the
// typing (`kw set osk <json>`); this only draws it. It never takes keyboard focus, so what it
// types lands in the window underneath.
PanelWindow {
    id: win

    readonly property var osk: Vars.osk
    readonly property real unit: Math.min(78, (screen ? screen.width : 1440) * 0.62 / 11.5)
    property bool mapped: false

    onOskChanged: {
        if (osk.open && !mapped) {
            screen = Hypr.focusedScreen();
            mapped = true;
        }
    }

    visible: mapped
    anchors.bottom: true
    margins.bottom: 28
    implicitWidth: card.width
    implicitHeight: card.height + 12
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "kw-osk"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Rectangle {
        id: card
        y: win.osk.open ? 0 : 12
        opacity: win.osk.open ? 1 : 0
        width: rows.width + 28
        height: rows.height + 28
        radius: 22
        color: Theme.bg0
        border.width: 1
        border.color: Theme.edge

        Behavior on y { NumberAnimation { duration: win.osk.open ? Theme.menuIn : Theme.menuOut; easing.type: Easing.OutCubic } }
        Behavior on opacity {
            NumberAnimation {
                duration: win.osk.open ? Theme.menuIn : Theme.menuOut
                onRunningChanged: if (!running && !win.osk.open) win.mapped = false
            }
        }

        Column {
            id: rows
            anchors.centerIn: parent
            spacing: 8

            Repeater {
                model: win.osk.rows || []

                Row {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property int rowIndex: index
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 8

                    Repeater {
                        model: row.modelData

                        Rectangle {
                            required property var modelData
                            required property int index
                            readonly property bool selected: win.osk.sel && win.osk.sel[0] === row.rowIndex && win.osk.sel[1] === index
                            readonly property bool lit: modelData.lit === true

                            width: win.unit * (modelData.w || 1) + 8 * ((modelData.w || 1) - 1)
                            height: win.unit * 0.82
                            radius: 12
                            color: selected ? Theme.fgHi : lit ? Theme.bg2 : Theme.bg1
                            border.width: lit && !selected ? 1 : 0
                            border.color: Theme.borderHard

                            T {
                                anchors.centerIn: parent
                                text: modelData.l
                                color: parent.selected ? Theme.bg0 : Theme.fg0
                                font.pixelSize: modelData.l.length > 1 ? 15 : 20
                                font.styleName: "Medium"
                            }
                        }
                    }
                }
            }
        }
    }
}
