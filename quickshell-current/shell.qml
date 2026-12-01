import QtQuick
import Quickshell
import Quickshell.Wayland
import "core"
import "services"
import "line"

// Current: a living line around every output. Edge strips at rest; panel surfaces appear only while a panel is open.
ShellRoot {
    id: root
    readonly property bool fullTest: Quickshell.env("MODEX_FULLSCREEN_TEST") === "1"
    Ipc { }
    Variants {
        model: Cfg.loaded ? Quickshell.screens : []     // never build with defaults first
        delegate: Scope {
            id: sc
            required property var modelData
            Field { id: fld; scr: sc.modelData }
            // MODEX_FULLSCREEN_TEST=1 builds the one-full-screen-surface variant instead (to measure the choice)
            LazyLoader { active: root.fullTest; FullTest { scr: sc.modelData; field: fld } }
            Strip { visible: !root.fullTest; scr: sc.modelData; field: fld; edge: 0 }
            Strip { visible: !root.fullTest; scr: sc.modelData; field: fld; edge: 1 }
            Strip { visible: !root.fullTest; scr: sc.modelData; field: fld; edge: 2 }
            Strip { visible: !root.fullTest; scr: sc.modelData; field: fld; edge: 3 }
            Surface { visible: !root.fullTest; scr: sc.modelData; field: fld; slot: fld.sEdge; idx: 0 }
            Surface { visible: !root.fullTest; scr: sc.modelData; field: fld; slot: fld.sUser; idx: 1 }
            Surface { visible: !root.fullTest; scr: sc.modelData; field: fld; slot: fld.sNote; idx: 2 }
            Surface { visible: !root.fullTest; scr: sc.modelData; field: fld; slot: fld.sDrop; idx: 3 }
            StatusBar { scr: sc.modelData; field: fld }
            Reserve { scr: sc.modelData; edge: 0 }
            Reserve { scr: sc.modelData; edge: 1 }
            Reserve { scr: sc.modelData; edge: 2 }
            Reserve { scr: sc.modelData; edge: 3 }
            Catcher { scr: sc.modelData; field: fld }
            Wallpaper { scr: sc.modelData }
        }
    }
}
