import QtQuick
import "../../core"
import "../../services"
import ".."

// Sanitized Spotify control & playback widget (Web API + MPRIS fallback).
Column {
    id: w
    property var wd: ({})
    spacing: Theme.sp(10)

    Row {
        width: parent.width
        spacing: Theme.sp(8)
        Rectangle {
            width: Theme.sp(8); height: width; radius: width / 2
            color: w.wd.playing ? Theme.ok : Theme.muted
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            text: w.wd.title ? (w.wd.title + (w.wd.artist ? "  —  " + w.wd.artist : "")) : "Spotify"
            width: parent.width - Theme.sp(16)
            color: Theme.text
            font.family: Theme.font; font.pixelSize: Theme.sp(15); font.weight: Font.Medium
            elide: Text.ElideRight; textFormat: Text.PlainText; renderType: Text.NativeRendering
        }
    }

    Text {
        visible: (w.wd.album || "") !== "" || (w.wd.device || "") !== ""
        width: parent.width
        text: [w.wd.album || "", w.wd.device || ""].filter(x => x !== "").join("  ·  ")
        color: Theme.muted
        font.family: Theme.font; font.pixelSize: Theme.sp(12)
        elide: Text.ElideRight; textFormat: Text.PlainText; renderType: Text.NativeRendering
    }

    Row {
        spacing: Theme.sp(8)
        Repeater {
            model: [
                { lbl: "Prev", cmd: "spotify previous" },
                { lbl: w.wd.playing ? "Pause" : "Play", cmd: w.wd.playing ? "spotify pause" : "spotify play" },
                { lbl: "Next", cmd: "spotify next" },
                { lbl: "Like", cmd: "like this spotify song" }
            ]
            Btn {
                required property var modelData
                width: bt.implicitWidth + Theme.sp(20); height: Theme.sp(26); radius: height / 2
                onClicked: AiService.ask(modelData.cmd)
                Text {
                    id: bt; anchors.centerIn: parent; text: parent.modelData.lbl
                    color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sp(11); font.weight: Font.Medium
                    textFormat: Text.PlainText; renderType: Text.NativeRendering
                }
            }
        }
    }

    Column {
        width: parent.width; spacing: Theme.sp(4)
        visible: Array.isArray(w.wd.tracks) && w.wd.tracks.length > 0
        Repeater {
            model: Array.isArray(w.wd.tracks) ? w.wd.tracks : []
            Text {
                required property var modelData
                width: w.width
                text: "♫  " + String(modelData.name || "") + " — " + String(modelData.artist || "")
                color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sp(12)
                elide: Text.ElideRight; textFormat: Text.PlainText; renderType: Text.NativeRendering
            }
        }
    }

    Column {
        width: parent.width; spacing: Theme.sp(4)
        visible: Array.isArray(w.wd.playlists) && w.wd.playlists.length > 0
        Repeater {
            model: Array.isArray(w.wd.playlists) ? w.wd.playlists : []
            Text {
                required property var modelData
                width: w.width
                text: String(modelData.name || "") + "  (" + String(modelData.tracks || 0) + " tracks)"
                color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sp(12)
                elide: Text.ElideRight; textFormat: Text.PlainText; renderType: Text.NativeRendering
            }
        }
    }
}
