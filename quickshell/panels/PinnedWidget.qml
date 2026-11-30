import QtQuick
import "../core"
import "../services"
import "../components"

// The widget pinned from an assistant answer. Only its kind is saved (shell.json hubWidget); the data is the
// last one received this session, so after a restart it stays empty until the assistant shows one again.
Item {
    id: p
    readonly property string kind: Settings.hubWidget
    readonly property var wd: AiService.lastByKind[kind] || null
    readonly property var files: ({ weather: "WeatherWidget", timer: "TimerWidget", math: "MathWidget", system: "SystemWidget", card: "CardWidget" })
    implicitHeight: ld.status === Loader.Ready && ld.item ? ld.item.implicitHeight : Theme.sp(56)
    Loader { id: ld; width: parent.width; active: p.wd !== null && p.files[p.kind] !== undefined
        source: active ? "../components/widgets/" + p.files[p.kind] + ".qml" : ""
        onLoaded: item.wd = p.wd }
    Binding { target: ld.item; property: "wd"; value: p.wd; when: ld.item !== null && p.wd !== null }
    Label { visible: p.wd === null; anchors.centerIn: parent; width: parent.width - Theme.s4; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
        text: p.kind === "" ? "Pin a widget from an answer" : "Ask the assistant for " + p.kind + " to fill this"; color: Theme.muted; elide: Text.ElideNone }
}
