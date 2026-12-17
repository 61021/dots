import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// The controller's on-screen keyboard. kw-pad-desktop (kw_pad_osk.py) owns the layout, the selected
// key, the suggestions and the typing (`kw set osk <json>`); this only draws it. It never takes
// keyboard focus, so what it types lands in the window underneath.
PanelWindow {
    id: win

    readonly property var osk: Vars.osk
    readonly property real unit: Math.min(46, (screen ? screen.width : 1440) * 0.4 / 11.5)
    readonly property real gap: 6
    readonly property real rowWidth: unit * 11.5 + gap * 10
    property bool mapped: false

    // Arabic is set in عشرة; it has no SemiBold, so its heavier step is Medium.
    function face(text) { return /[\u0600-\u06FF]/.test(text) ? "عشرة" : Theme.font; }

    onOskChanged: {
        if (osk.open && !mapped) {
            screen = Hypr.focusedScreen();
            mapped = true;
        }
    }

    visible: mapped
    // Like the menus: top-anchored under the bar's exclusive zone, dropping out from under it.
    anchors.top: true
    implicitWidth: card.width
    implicitHeight: card.height + 12
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "kw-osk"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Rectangle {
        id: card
        y: win.osk.open ? 6 : -6
        opacity: win.osk.open ? 1 : 0
        width: body.width + 20
        height: body.height + 20
        radius: 18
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
            id: body
            anchors.centerIn: parent
            spacing: win.gap

            // Suggestions: always the same height, so the keys never jump when they come and go.
            Row {
                id: strip
                readonly property var words: win.osk.sugg || []
                // Arabic reads right to left, so its first (RB) suggestion sits on the right.
                layoutDirection: win.osk.rtl ? Qt.RightToLeft : Qt.LeftToRight
                width: win.rowWidth
                height: win.unit * 0.78

                Repeater {
                    model: strip.words

                    Rectangle {
                        required property string modelData
                        required property int index
                        readonly property bool selected: win.osk.sel && win.osk.sel[0] === -1 && win.osk.sel[1] === index

                        width: strip.width / strip.words.length
                        height: strip.height
                        radius: 10
                        color: selected ? Theme.fgHi : Theme.bg0

                        T {
                            anchors.centerIn: parent
                            width: parent.width - 16
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData
                            color: parent.selected ? Theme.bg0 : index === 0 ? Theme.fgHi : Theme.fg0
                            font.family: win.face(modelData)
                            font.pixelSize: 15
                            font.styleName: index === 0 ? (font.family === Theme.font ? "SemiBold" : "Medium") : "Regular"
                        }
                        // Thin divider between words, hidden beside the selected one.
                        Rectangle {
                            visible: index > 0 && !parent.selected && !(win.osk.sel[0] === -1 && win.osk.sel[1] === index - 1)
                            anchors.verticalCenter: parent.verticalCenter
                            x: win.osk.rtl ? parent.width - 1 : 0
                            width: 1
                            height: parent.height * 0.45
                            color: Theme.edge
                        }
                    }
                }
            }

            Repeater {
                model: win.osk.rows || []

                Row {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property int rowIndex: index
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: win.gap

                    Repeater {
                        model: row.modelData

                        Rectangle {
                            id: key
                            required property var modelData
                            required property int index
                            readonly property bool selected: win.osk.sel && win.osk.sel[0] === row.rowIndex && win.osk.sel[1] === index
                            readonly property int tick: win.osk.tick || 0

                            // A typed key dips for a moment, so a press on the pad shows on screen.
                            onTickChanged: if (selected) dip.restart()

                            width: win.unit * (modelData.w || 1) + win.gap * ((modelData.w || 1) - 1)
                            height: win.unit * 0.86
                            radius: 10
                            color: selected ? Theme.fgHi : modelData.lit ? Theme.fg1 : modelData.fn ? Theme.bg2 : Theme.bg1

                            SequentialAnimation {
                                id: dip
                                NumberAnimation { target: key; property: "scale"; to: 0.9; duration: 60; easing.type: Easing.OutCubic }
                                NumberAnimation { target: key; property: "scale"; to: 1; duration: 120; easing.type: Easing.OutCubic }
                            }

                            Image {
                                visible: modelData.icon !== ""
                                anchors.centerIn: parent
                                width: 20
                                height: 20
                                sourceSize: Qt.size(40, 40)
                                source: modelData.icon !== "" ? Theme.icon(modelData.icon + (key.selected || modelData.lit ? "-dark" : "")) : ""
                            }
                            T {
                                visible: modelData.icon === ""
                                anchors.centerIn: parent
                                text: modelData.l
                                color: key.selected ? Theme.bg0 : modelData.l === "space" || modelData.l === "مسافة" ? Theme.fg1 : Theme.fg0
                                font.family: win.face(modelData.l)
                                font.pixelSize: modelData.l.length > 1 ? 13 : /[\u0600-\u06FF]/.test(modelData.l) ? 19 : 17
                                font.styleName: "Medium"
                            }
                        }
                    }
                }
            }
        }
    }
}
