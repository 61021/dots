import QtQuick
import Quickshell.Services.Mpris
import Quickshell.Widgets
import qs
import qs.components

// Now playing. A player counts when it carries a real track (an artist or a
// length); a music app wins over a browser tab, playing over paused. A browser
// tab that only names itself (a chat tab after its notification blip) shows
// once it has kept playing for three seconds, and never while paused.
Rectangle {
    id: root

    function browser(p: var): bool {
        return /firefox|chrom|brave|vivaldi|zen|librewolf/i.test(p.desktopEntry + " " + p.identity + " " + p.dbusName);
    }
    function track(p: var): bool {
        return p.trackTitle !== "" && (p.trackArtist !== "" || (p.lengthSupported && p.length > 0));
    }
    readonly property var best: {
        let pick = null, rank = 9;
        for (const p of Mpris.players.values) {
            if (!track(p)) continue;
            const r = (p.isPlaying ? 0 : 2) + (browser(p) ? 1 : 0);
            if (r < rank) { pick = p; rank = r; }
        }
        return pick;
    }
    readonly property var loose: {
        for (const p of Mpris.players.values)
            if (p.isPlaying && p.trackTitle !== "" && !track(p)) return p;
        return null;
    }
    property bool looseHeld: false
    onLooseChanged: if (loose === null) looseHeld = false
    Timer {
        interval: 3000
        running: root.loose !== null && !root.looseHeld
        onTriggered: root.looseHeld = true
    }

    readonly property var player: best !== null ? best : looseHeld ? loose : null
    readonly property bool has: player !== null

    component Ctl: Btn {
        id: ctl
        property string icon
        property bool primary: false
        property bool can: true
        width: 28
        height: 28
        radius: 14
        opacity: can ? 1 : 0.35
        base: primary ? Theme.fgHi : "transparent"
        hoverTint: primary ? Qt.rgba(0, 0, 0, 0.1) : Qt.rgba(1, 1, 1, 0.08)
        pressTint: primary ? Qt.rgba(0, 0, 0, 0.18) : Qt.rgba(1, 1, 1, 0.12)
        Icon { anchors.centerIn: parent; name: ctl.icon; size: ctl.primary ? 14 : 16 }
    }

    width: parent ? parent.width : 0
    height: 72
    radius: 14
    color: Theme.bg1
    border.width: 1
    border.color: Theme.borderSoft

    ClippingRectangle {
        id: art
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        width: 52
        height: 52
        radius: 10
        color: Qt.rgba(1, 1, 1, 0.05)
        Icon {
            anchors.centerIn: parent
            visible: cover.status !== Image.Ready
            name: "music-notes"
            size: 24
        }
        Image {
            id: cover
            anchors.fill: parent
            source: root.has ? root.player.trackArtUrl : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: 104
            sourceSize.height: 104
            opacity: status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.fast } }
        }
    }
    Column {
        anchors.left: art.right
        anchors.leftMargin: 12
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: 5
        Column {
            width: parent.width
            T {
                width: parent.width
                text: root.has ? root.player.trackTitle : ""
                color: Theme.fgHi
                font.styleName: "SemiBold"
            }
            T {
                width: parent.width
                visible: text !== ""
                text: root.has ? root.player.trackArtist : ""
                font.pixelSize: 12
                color: Theme.fg1
            }
        }
        Row {
            spacing: 4
            Ctl { icon: "skip-back"; can: root.has && root.player.canGoPrevious; onClicked: if (can) root.player.previous() }
            Ctl { icon: root.has && root.player.isPlaying ? "pause-ink" : "play-ink"; primary: true; can: root.has && root.player.canTogglePlaying; onClicked: if (can) root.player.togglePlaying() }
            Ctl { icon: "skip-forward"; can: root.has && root.player.canGoNext; onClicked: if (can) root.player.next() }
        }
    }
}
