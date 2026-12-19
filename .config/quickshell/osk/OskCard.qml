import QtQuick
import qs
import qs.components

// The controller keyboard's card, drawn from `osk` (kw_pad_osk.py's state): by osk/Osk.qml over the
// desktop and by lock/Lock.qml on the lock screen. It never takes keyboard focus.
Rectangle {
    id: root

    required property var osk
    property real span: 1440
    readonly property real unit: Math.min(46, span * 0.4 / 11.5)
    readonly property real gap: 6
    readonly property real rowWidth: unit * 11.5 + gap * 10

    signal hidden

    // Arabic in IBM Plex Sans Arabic, like the rest of the desktop (fontconfig 60-font-preferences).
    function face(text) { return /[\u0600-\u06FF]/.test(text) ? "IBM Plex Sans Arabic" : Theme.font; }

    opacity: root.osk.open ? 1 : 0
    width: body.width + 20
    height: body.height + 20
    radius: 18
    color: Theme.bg0
    border.width: 1
    border.color: Theme.edge

    Behavior on y { NumberAnimation { duration: root.osk.open ? Theme.menuIn : Theme.menuOut; easing.type: Easing.OutCubic } }
    Behavior on opacity {
        NumberAnimation {
            duration: root.osk.open ? Theme.menuIn : Theme.menuOut
            onRunningChanged: if (!running && !root.osk.open) root.hidden()
        }
    }

    Column {
        id: body
        anchors.centerIn: parent
        spacing: root.gap

        // Suggestions: always the same height, so the keys never jump when they come and go.
        Row {
            id: strip
            readonly property var words: root.osk.sugg || []
            // Arabic reads right to left, so its first (RB) suggestion sits on the right.
            layoutDirection: root.osk.rtl ? Qt.RightToLeft : Qt.LeftToRight
            width: root.rowWidth
            height: root.unit * 0.78

            Repeater {
                model: strip.words

                Rectangle {
                    required property string modelData
                    required property int index
                    readonly property bool selected: root.osk.sel && root.osk.sel[0] === -1 && root.osk.sel[1] === index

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
                        font.family: root.face(modelData)
                        font.pixelSize: 15
                        font.styleName: index === 0 ? "SemiBold" : "Regular"
                    }
                    // Thin divider between words, hidden beside the selected one.
                    Rectangle {
                        visible: index > 0 && !parent.selected && !(root.osk.sel[0] === -1 && root.osk.sel[1] === index - 1)
                        anchors.verticalCenter: parent.verticalCenter
                        x: root.osk.rtl ? parent.width - 1 : 0
                        width: 1
                        height: parent.height * 0.45
                        color: Theme.edge
                    }
                }
            }
        }

        Repeater {
            model: root.osk.rows || []

            Row {
                id: row
                required property var modelData
                required property int index
                readonly property int rowIndex: index
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: root.gap

                Repeater {
                    model: row.modelData

                    Rectangle {
                        id: key
                        required property var modelData
                        required property int index
                        readonly property bool selected: root.osk.sel && root.osk.sel[0] === row.rowIndex && root.osk.sel[1] === index
                        readonly property int tick: root.osk.tick || 0

                        // A typed key dips for a moment, so a press on the pad shows on screen.
                        onTickChanged: if (selected) dip.restart()

                        width: root.unit * (modelData.w || 1) + root.gap * ((modelData.w || 1) - 1)
                        height: root.unit * 0.86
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
                            font.family: root.face(modelData.l)
                            font.pixelSize: modelData.l.length > 1 ? 13 : /[\u0600-\u06FF]/.test(modelData.l) ? 19 : 17
                            font.styleName: "Medium"
                        }
                    }
                }
            }
        }
    }
}
