import QtQuick
import QtQuick.Shapes

// Fallback vector icon with the same API as quickshell/components/Icon.qml (name, size, color), 24x24 grid, stroked.
// Replace this file with a link to that component when it lands.
Item {
    id: ic
    property string name: ""
    property int size: 18
    property color color: "white"
    width: size; height: size
    readonly property var paths: ({
        wifi: "M2 9a15 15 0 0 1 20 0 M5.5 12.8a10 10 0 0 1 13 0 M9 16.4a5 5 0 0 1 6 0 M12 20h.01",
        "wifi-off": "M3 3l18 18 M2 9a15 15 0 0 1 5-3 M9 16.4a5 5 0 0 1 6 0 M12 20h.01 M5.5 12.8a10 10 0 0 1 3-1.9",
        bluetooth: "M7 7l10 10-5 5V2l5 5L7 17",
        volume: "M4 9v6h4l5 4V5L8 9z M16 8.5a5 5 0 0 1 0 7 M18.5 6a8.5 8.5 0 0 1 0 12",
        "volume-mute": "M4 9v6h4l5 4V5L8 9z M17 9l5 6 M22 9l-5 6",
        sun: "M12 8a4 4 0 1 0 0 8 4 4 0 1 0 0-8z M12 2v2.5 M12 19.5V22 M2 12h2.5 M19.5 12H22 M4.9 4.9l1.8 1.8 M17.3 17.3l1.8 1.8 M4.9 19.1l1.8-1.8 M17.3 6.7l1.8-1.8",
        battery: "M3 8h15v8H3z M18 10.5h3v3h-3z",
        bolt: "M13 2L5 14h6l-1 8 8-12h-6z",
        image: "M4 5h16v14H4z M4 16l5-5 4 4 3-3 4 4 M15 9h.01",
        mic: "M12 3a3 3 0 0 0-3 3v6a3 3 0 0 0 6 0V6a3 3 0 0 0-3-3z M6 11a6 6 0 0 0 12 0 M12 17v4",
        "mic-off": "M3 3l18 18 M9 6a3 3 0 0 1 6 0v5 M6 11a6 6 0 0 0 9 5 M12 17v4",
        clock: "M12 3a9 9 0 1 0 0 18 9 9 0 1 0 0-18z M12 7v5l3 2",
        calendar: "M4 6h16v14H4z M4 10h16 M8 3v4 M16 3v4",
        play: "M7 4l12 8-12 8z",
        pause: "M7 4v16 M17 4v16",
        next: "M5 5l10 7-10 7z M19 5v14",
        prev: "M19 5l-10 7 10 7z M5 5v14",
        close: "M6 6l12 12 M18 6L6 18",
        plus: "M12 5v14 M5 12h14",
        settings: "M4 7h10 M18 7h2 M4 17h2 M10 17h10 M16 4v6 M8 14v6",
        file: "M6 3h8l4 4v14H6z M14 3v4h4",
        folder: "M3 6h7l2 2h9v11H3z",
        send: "M3 12l18-8-6 17-3-7z",
        bell: "M6 17V11a6 6 0 0 1 12 0v6l2 2H4z M10 21h4",
        search: "M11 4a7 7 0 1 0 0 14 7 7 0 1 0 0-14z M16 16l5 5",
        check: "M4 12l5 5L20 6",
        undo: "M9 5L4 10l5 5 M4 10h10a6 6 0 0 1 0 12h-3",
        chevron: "M9 6l6 6-6 6",
        grid: "M4 4h6v6H4z M14 4h6v6h-6z M4 14h6v6H4z M14 14h6v6h-6z",
        moon: "M20 14A8 8 0 0 1 10 4a8 8 0 1 0 10 10z",
        cloud: "M7 18a4 4 0 0 1-.5-8A6 6 0 0 1 18 11a3.5 3.5 0 0 1-.5 7z",
        timer: "M12 5a8 8 0 1 0 0 16 8 8 0 1 0 0-16z M12 9v4 M9 2h6",
        stop: "M6 6h12v12H6z",
        copy: "M8 8h12v12H8z M4 16V4h12",
        layers: "M12 2L2 7l10 5 10-5-10-5z M2 12l10 5 10-5 M2 17l10 5 10-5",
        refresh: "M20 11a8 8 0 0 0-14.5-3.5 M4 4v4h4 M4 13a8 8 0 0 0 14.5 3.5 M20 20v-4h-4",
        trash: "M4 7h16 M9 7V4h6v3 M7 7l1 13h8l1-13"
    })
    visible: name !== "" && (paths[name] || "") !== ""
    Shape {
        width: 24; height: 24
        scale: ic.size / 24
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: ic.color; strokeWidth: 1.8; fillColor: "transparent"
            capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            PathSvg { path: ic.paths[ic.name] || "" }
        }
    }
}
