import QtQuick
import Quickshell.Widgets
import "../core"
import "../services"
import "."

// What is about to be asked without typing it all: the running recording (a live wave), or the selected text or picked screen
// region with its chips. Everything shown here is plain text or our own temporary picture.
Column {
    id: a
    spacing: 12
    readonly property var att: AiInput.attach
    // The height it needs, from the state alone. The panel sizes itself with this: a positioner's implicit height drops to 0
    // while the content is hidden, which made panel size and visibility chase each other and froze the shell.
    readonly property real tall: {
        const h = [];
        if (AiInput.recording) h.push(84);
        if (AiInput.notice !== "") h.push(err.implicitHeight);
        if (att !== null) h.push(att.kind === "image" ? 150 : quote.implicitHeight, 30);
        return h.reduce((s, x) => s + x, 0) + Math.max(0, h.length - 1) * spacing;
    }
    function clock(s) { const n = Math.floor(s); return Math.floor(n / 60) + ":" + (n % 60 < 10 ? "0" : "") + (n % 60); }

    // ---- recording
    Item {
        id: rec
        width: a.width; height: visible ? 84 : 0; visible: AiInput.recording
        property bool counted: false
        function count(on) { if (on !== counted) { counted = on; AiInput.indicators += on ? 1 : -1; } }
        onVisibleChanged: count(visible)
        Component.onCompleted: count(visible)
        Component.onDestruction: count(false)
        Row {
            id: wave
            height: 44; spacing: 3
            anchors.horizontalCenter: parent.horizontalCenter
            readonly property int n: 40
            Repeater {
                model: wave.n
                Rectangle {
                    required property int index
                    readonly property real v: { const i = AiInput.levels.length - wave.n + index; return i >= 0 ? AiInput.levels[i] : 0; }
                    anchors.verticalCenter: parent.verticalCenter
                    width: 4; radius: width / 2
                    height: 4 + v * 40
                    color: Pal.accent
                    opacity: 0.35 + 0.65 * index / wave.n
                    Behavior on height { enabled: Cfg.motion; NumberAnimation { duration: 80 } }
                }
            }
        }
        Row {
            y: 60; anchors.horizontalCenter: parent.horizontalCenter; spacing: 8
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 8; height: width; radius: width / 2; color: Pal.bad }
            Text { text: "Recording " + a.clock(AiInput.seconds) + "  ·  Enter sends, Esc cancels"; color: Pal.muted; font.family: "Inter"; font.pixelSize: 12; textFormat: Text.PlainText; renderType: Text.NativeRendering }
        }
    }

    Text { id: err; visible: AiInput.notice !== ""; width: a.width; text: AiInput.notice; color: Pal.bad; wrapMode: Text.Wrap; textFormat: Text.PlainText
        font.family: "Inter"; font.pixelSize: 14; renderType: Text.NativeRendering }

    // ---- the selected text
    Item {
        visible: a.att !== null && a.att.kind === "selection"; width: a.width; height: visible ? quote.implicitHeight : 0
        Rectangle { width: 3; height: parent.height; radius: width / 2; color: Pal.accent }
        Text { id: quote; x: 14; width: parent.width - x
            text: a.att !== null && a.att.kind === "selection" ? a.att.text.slice(0, 600) + (a.att.clipped ? " …" : "") : ""
            color: Pal.muted; wrapMode: Text.Wrap; maximumLineCount: 4; elide: Text.ElideRight; lineHeight: 1.35; textFormat: Text.PlainText
            font.family: "Inter"; font.pixelSize: 13; renderType: Text.NativeRendering }
    }
    // ---- the picked region
    Item {
        visible: a.att !== null && a.att.kind === "image"; width: a.width; height: visible ? 150 : 0
        ClippingRectangle {
            width: shot.status === Image.Ready ? Math.min(parent.width, Math.max(60, height * shot.implicitWidth / Math.max(1, shot.implicitHeight))) : 220
            height: parent.height; radius: 10; color: Pal.chip
            Image { id: shot; anchors.fill: parent; fillMode: Image.PreserveAspectFit; asynchronous: true; cache: false; sourceSize.height: 400
                source: a.att !== null && a.att.kind === "image" && a.att.path !== "" ? "file://" + a.att.path : "" }
            Icon { anchors.centerIn: parent; visible: shot.status !== Image.Ready; name: "image"; size: 28; color: Pal.muted }
        }
    }

    // ---- chips
    Row {
        visible: a.att !== null; height: 30; spacing: 8
        Repeater {
            model: AiInput.chips
            Rectangle { id: chip; required property var modelData; height: 30; width: t.width + 24; radius: height / 2
                color: ma.containsMouse ? Pal.accent : Pal.chip; border.width: 1; border.color: Pal.cardBorder
                CText { id: t; anchors.centerIn: parent; boxH: 20; bold: true; text: chip.modelData.label; color: ma.containsMouse ? Pal.accentText : Pal.text }
                MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: AiInput.chip(chip.modelData.id) } }
        }
    }
}
