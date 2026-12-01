import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import "../core"
import "../services"
import "../ui"

// Caelestia-clean top status bar integrated inside the 34 px top frame (or top notches).
// Only the three interactive pill groups receive pointer events; zero accidental hover popups.
PanelWindow {
    id: w
    required property var scr
    required property var field

    screen: scr
    anchors { top: true; left: true; right: true }
    readonly property bool isBezel: Cfg.statusStyle === "bezel"
    readonly property real notchH: (w.field && "statusNotchH" in w.field && w.field.statusNotchH > 0) ? w.field.statusNotchH : 26
    implicitHeight: isBezel ? Math.max(34, Cfg.topReserve) : Math.max(38, Cfg.thickness + w.notchH + 4)
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "modex-status"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    visible: Cfg.statusStyle !== "hidden"
    onVisibleChanged: if (!visible) switchT.stop()

    readonly property var wss: Niri.wsFor(w.scr ? w.scr.name : "")
    readonly property var activeWs: {
        for (const ws of w.wss) if (ws && ws.is_active) return ws;
        return null;
    }
    readonly property var focusedWin: {
        const fw = Niri.focusedWindow;
        if (!fw) return null;
        if (w.activeWs && fw.workspace_id === w.activeWs.id) return fw;
        if (Niri.focusedOutput === (w.scr ? w.scr.name : "")) return fw;
        return null;
    }
    readonly property string focusedTitle: {
        const fw = w.focusedWin;
        if (!fw) return "";
        const title = (fw.title || "").trim();
        const app = (fw.app_id || "").trim();
        return title !== "" ? title : app;
    }

    readonly property real edgeMargin: isBezel ? 14 : 36
    readonly property real pillH: 24
    readonly property real clusterH: isBezel ? Math.max(34, Cfg.topReserve) : Math.max(24, Cfg.thickness + w.notchH - 2)
    readonly property real pillY: isBezel ? Math.round((height - pillH) / 2) : Math.max(2, Math.round((clusterH - pillH) / 2))

    function slotOverlapsRect(rx, rw, pad) {
        if (!w.field) return false;
        const p = (pad !== undefined) ? pad : 18;
        const checkSlot = (sl) => {
            if (!sl || sl.edge !== 0) return false;
            if (!sl.want && !sl.pendingOpen && sl.dep < 12) return false;
            const half = Math.max(sl.hw, sl.len * 0.5);
            const s0 = sl.centre - half - p;
            const s1 = sl.centre + half + p;
            return (rx + rw) > s0 && rx < s1;
        };
        return checkSlot(w.field.sEdge) || checkSlot(w.field.sUser) || checkSlot(w.field.sNote);
    }

    readonly property bool wsObscured: slotOverlapsRect(wsPill.x, wsPill.width, 18)
    readonly property bool winObscured: slotOverlapsRect(winTitleBox.x, winTitleBox.width, 16)
    readonly property bool centreObscured: slotOverlapsRect(centrePill.x, centrePill.width, 18)
    readonly property bool rightObscured: slotOverlapsRect(rightPill.x, rightPill.width, 18)

    readonly property string openEdgeKind: (w.field && w.field.sEdge && (w.field.sEdge.want || w.field.sEdge.pendingOpen)) ? w.field.sEdge.kind : ""
    readonly property bool settingsOpen: !!(w.field && w.field.userKind === "settings")

    Region {
        id: pillMask
        Region { item: leftMaskProxy }
        Region { item: centreMaskProxy }
        Region { item: rightMaskProxy }
    }
    mask: pillMask

    Item {
        id: leftMaskProxy
        visible: false
        x: wsPill.x
        y: wsPill.y
        width: (w.visible && !w.wsObscured) ? wsPill.width : 0
        height: (w.visible && !w.wsObscured) ? wsPill.height : 0
    }
    Item {
        id: centreMaskProxy
        visible: false
        x: centrePill.x
        y: centrePill.y
        width: (w.visible && !w.centreObscured) ? centrePill.width : 0
        height: (w.visible && !w.centreObscured) ? centrePill.height : 0
    }
    Item {
        id: rightMaskProxy
        visible: false
        x: rightPill.x
        y: rightPill.y
        width: (w.visible && !w.rightObscured) ? rightPill.width : 0
        height: (w.visible && !w.rightObscured) ? rightPill.height : 0
    }

    function syncWidths() {
        if (!w.field) return;
        const show = Cfg.statusStyle !== "hidden";
        if ("statusLeftW" in w.field) w.field.statusLeftW = show ? wsPill.width : 0;
        if ("statusCentreW" in w.field) w.field.statusCentreW = show ? centrePill.width : 0;
        if ("statusRightW" in w.field) w.field.statusRightW = show ? rightPill.width : 0;
    }

    Component.onCompleted: syncWidths()
    onFieldChanged: syncWidths()
    Connections {
        target: Cfg
        function onStatusStyleChanged() { w.syncWidths(); }
    }

    Timer {
        id: switchT
        property string purpose: ""
        property real cx: 0
        interval: 150
        onTriggered: {
            if (!w.field || purpose === "") return;
            w.field.pinned = true;
            const z = w.field.sizeOf(purpose, 0);
            w.field.openSlot(w.field.sEdge, purpose, 0, cx, z.len, z.dep);
            w.field.grab(0);
        }
    }

    Timer {
        id: hoverOpenT
        property string purpose: ""
        property real cx: 0
        interval: Math.max(80, Cfg.delay)
        onTriggered: {
            if (!w.field || Cur.noHover || w.field.pinned || w.field.userKind !== "" || w.field.dragging > 0 || w.field.kbdSlot >= 0) return;
            if (w.field.sEdge.want && w.field.sEdge.edge === 0 && w.field.sEdge.kind === purpose) return;
            w.field.openEdge(0, purpose, cx);
        }
    }
    Timer {
        id: hoverCloseT
        interval: Math.max(220, Cfg.closeDelay)
        onTriggered: {
            if (!w.field || w.field.pinned || w.field.overPanel || w.field.dragging > 0 || w.field.kbdSlot === 0) return;
            if (w.field.sEdge.want && w.field.sEdge.edge === 0) w.field.closeSlot(w.field.sEdge);
        }
    }
    function hoverCluster(on, purpose, cx) {
        if (!w.field || Cur.noHover) return;
        if (on) {
            hoverCloseT.stop();
            if (w.field.pinned || w.field.userKind !== "") return;
            hoverOpenT.purpose = purpose;
            hoverOpenT.cx = cx;
            hoverOpenT.restart();
        } else {
            if (hoverOpenT.purpose === purpose) hoverOpenT.stop();
            if (!w.field.pinned && w.field.sEdge.want && w.field.sEdge.edge === 0) hoverCloseT.restart();
        }
    }

    function toggleCluster(purpose, cx) {
        if (!w.field) return;
        hoverOpenT.stop();
        hoverCloseT.stop();
        switchT.stop();
        const sameOpen = (w.field.sEdge.want || w.field.sEdge.pendingOpen) && w.field.sEdge.kind === purpose && w.field.pinned;
        if (sameOpen) {
            w.field.dismiss();
            return;
        }
        const wasDifferentEdgePos = w.field.sEdge.edge === 0 && (w.field.sEdge.want || w.field.sEdge.dep > 20) && Math.abs(w.field.sEdge.centre - cx) > 60;
        for (const o of Cur.fields) if (o !== w.field) o.dismiss();
        w.field.dismiss();
        if (wasDifferentEdgePos) {
            switchT.purpose = purpose;
            switchT.cx = cx;
            switchT.restart();
            return;
        }
        w.field.pinned = true;
        const z = w.field.sizeOf(purpose, 0);
        w.field.openSlot(w.field.sEdge, purpose, 0, cx, z.len, z.dep);
        w.field.grab(0);
    }

    function toggleSettings() {
        if (!w.field) return;
        switchT.stop();
        if (w.field.userKind === "settings") {
            Cur.dismiss();
            return;
        }
        for (const o of Cur.fields) if (o !== w.field) o.dismiss();
        w.field.openUser("settings", "", false);
    }

    Item {
        id: bar
        anchors.fill: parent

        // ---- Left group: Workspaces pill + subtle active window title beside it
        Rectangle {
            id: wsPill
            x: w.edgeMargin
            y: w.pillY
            width: Math.max(30, wsRow.implicitWidth + 20)
            height: w.pillH
            radius: 11
            color: w.isBezel ? Pal.card : "transparent"
            border.width: w.isBezel ? 1 : 0
            border.color: w.openEdgeKind === "workspaces" ? Pal.accent : Pal.cardBorder
            opacity: w.wsObscured ? 0 : 1
            onWidthChanged: w.syncWidths()
            Behavior on opacity { enabled: Cfg.motion; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
            Behavior on color { enabled: Cfg.motion; ColorAnimation { duration: 160 } }
            Behavior on border.color { enabled: Cfg.motion; ColorAnimation { duration: 160 } }

            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: Pal.chipHover
                opacity: (!w.wsObscured && wsMa.containsMouse) ? 1 : 0
                Behavior on opacity { enabled: Cfg.motion; NumberAnimation { duration: 120 } }
            }

            MouseArea {
                id: wsMa
                anchors.fill: parent
                enabled: !w.wsObscured
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onContainsMouseChanged: w.hoverCluster(containsMouse, "workspaces", wsPill.x + wsPill.width / 2)
                onClicked: w.toggleCluster("workspaces", wsPill.x + wsPill.width / 2)
            }

            Row {
                id: wsRow
                anchors.centerIn: parent
                spacing: 6
                Repeater {
                    model: w.wss
                    Rectangle {
                        id: wsDot
                        required property var modelData
                        readonly property bool active: !!(modelData && modelData.is_active)
                        readonly property bool urgent: !!(modelData && modelData.is_urgent) || Niri.winsFor(modelData ? modelData.id : -1).some(win => win && win.is_urgent)
                        readonly property bool occupied: Niri.winsFor(modelData ? modelData.id : -1).length > 0
                        anchors.verticalCenter: parent.verticalCenter
                        width: wsDot.active ? 20 : 6
                        height: 6
                        radius: 3
                        color: wsDot.urgent ? Pal.warn : (wsDot.active ? Pal.accent : Pal.muted)
                        opacity: (wsDot.active || wsDot.urgent) ? 1 : (wsDot.occupied ? 0.88 : 0.42)
                        Behavior on width { enabled: Cfg.motion; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        Behavior on color { enabled: Cfg.motion; ColorAnimation { duration: 160 } }
                    }
                }
                Rectangle {
                    visible: w.wss.length === 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: 6
                    height: 6
                    radius: 3
                    color: Pal.muted
                    opacity: 0.42
                }
            }

            WheelHandler {
                enabled: !w.wsObscured
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                property double lastStepMs: 0
                onWheel: e => {
                    const dy = Math.abs(e.angleDelta.y) >= Math.abs(e.angleDelta.x) ? e.angleDelta.y : e.angleDelta.x;
                    if (Math.abs(dy) < 1) return;
                    const now = Date.now();
                    if (now - lastStepMs < 120) return;
                    lastStepMs = now;
                    Niri.step(dy < 0 ? 1 : -1);
                }
            }
        }

        Item {
            id: winTitleBox
            readonly property real maxWinW: Math.max(0, Math.min(220, centrePill.x - (wsPill.x + wsPill.width + 10) - 16))
            x: wsPill.x + wsPill.width + 10
            y: w.pillY
            width: Math.min(maxWinW, winTxt.implicitWidth)
            height: w.pillH
            visible: w.isBezel && w.focusedTitle !== "" && maxWinW >= 44
            opacity: w.winObscured ? 0 : 1
            Behavior on opacity { enabled: Cfg.motion; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

            Text {
                id: winTxt
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                text: w.focusedTitle
                color: Pal.muted
                elide: Text.ElideRight
                maximumLineCount: 1
                textFormat: Text.PlainText
                font.family: "Inter"
                font.pixelSize: 12
                font.weight: Font.Medium
                renderType: Text.NativeRendering
            }
        }

        // ---- Centre group: Dynamic Island-style pill (Clock + playing Media)
        Rectangle {
            id: centrePill
            readonly property real maxCentreW: Math.max(120, Math.min(340, w.width - wsPill.width - rightPill.width - 2 * w.edgeMargin - 32))
            x: Math.round((w.width - width) / 2)
            y: w.pillY
            width: Math.min(maxCentreW, Math.max(58, centreRow.implicitWidth + 8))
            height: w.pillH
            radius: 12
            color: w.isBezel ? Pal.card : "transparent"
            border.width: w.isBezel ? 1 : 0
            border.color: (w.openEdgeKind === "time" || w.openEdgeKind === "media") ? Pal.accent : Pal.cardBorder
            opacity: w.centreObscured ? 0 : 1
            onWidthChanged: w.syncWidths()
            Behavior on width { enabled: Cfg.motion; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on opacity { enabled: Cfg.motion; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
            Behavior on color { enabled: Cfg.motion; ColorAnimation { duration: 160 } }
            Behavior on border.color { enabled: Cfg.motion; ColorAnimation { duration: 160 } }

            Row {
                id: centreRow
                anchors.centerIn: parent
                spacing: 4

                Item {
                    id: clockSeg
                    width: clockInner.implicitWidth + 14
                    height: 20
                    anchors.verticalCenter: parent.verticalCenter

                    Rectangle {
                        anchors.fill: parent
                        radius: 10
                        color: Pal.chipHover
                        opacity: (!w.centreObscured && clockMa.containsMouse) ? 1 : 0
                        Behavior on opacity { enabled: Cfg.motion; NumberAnimation { duration: 120 } }
                    }

                    Row {
                        id: clockInner
                        anchors.centerIn: parent
                        spacing: 6
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Clock.time
                            color: Pal.text
                            textFormat: Text.PlainText
                            font.family: "Inter"
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            font.features: ({ "tnum": 1 })
                            renderType: Text.NativeRendering
                        }
                        Rectangle {
                            visible: AiService.runningTimers.length > 0 && !Media.playing
                            anchors.verticalCenter: parent.verticalCenter
                            width: 6
                            height: 6
                            radius: 3
                            color: Pal.accent
                        }
                    }

                    MouseArea {
                        id: clockMa
                        anchors.fill: parent
                        enabled: !w.centreObscured
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: w.hoverCluster(containsMouse, "time", centrePill.x + centrePill.width / 2)
                onClicked: w.toggleCluster("time", centrePill.x + centrePill.width / 2)
                    }
                }

                Rectangle {
                    visible: Media.playing
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: 12
                    color: Pal.cardBorder
                }

                Item {
                    id: mediaSeg
                    visible: Media.playing
                    readonly property real availW: Math.max(40, centrePill.maxCentreW - clockSeg.width - 18)
                    width: Math.min(availW, mediaInner.implicitWidth + 14)
                    height: 20
                    anchors.verticalCenter: parent.verticalCenter

                    Rectangle {
                        anchors.fill: parent
                        radius: 10
                        color: Pal.chipHover
                        opacity: (!w.centreObscured && mediaMa.containsMouse) ? 1 : 0
                        Behavior on opacity { enabled: Cfg.motion; NumberAnimation { duration: 120 } }
                    }

                    Row {
                        id: mediaInner
                        anchors.centerIn: parent
                        spacing: 6

                        Item {
                            anchors.verticalCenter: parent.verticalCenter
                            width: artImg.status === Image.Ready ? 14 : 7
                            height: 14
                            Rectangle {
                                visible: artImg.status === Image.Ready
                                anchors.fill: parent
                                radius: 7
                                color: Pal.chip
                                clip: true
                                Image {
                                    id: artImg
                                    anchors.fill: parent
                                    source: Media.art
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    sourceSize.width: 28
                                    sourceSize.height: 28
                                }
                            }
                            Rectangle {
                                visible: artImg.status !== Image.Ready
                                anchors.centerIn: parent
                                width: 7
                                height: 7
                                radius: 3.5
                                color: Pal.accent
                            }
                        }

                        Text {
                            id: mediaTxt
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(Math.max(24, mediaSeg.availW - 36), implicitWidth)
                            text: Media.title !== "" ? Media.title : (Media.artist !== "" ? Media.artist : "Playing")
                            color: Pal.text
                            elide: Text.ElideRight
                            maximumLineCount: 1
                            textFormat: Text.PlainText
                            font.family: "Inter"
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            renderType: Text.NativeRendering
                        }
                    }

                    MouseArea {
                        id: mediaMa
                        anchors.fill: parent
                        enabled: !w.centreObscured
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: w.toggleCluster("media", centrePill.x + centrePill.width / 2)
                    }
                }
            }
        }

        // ---- Right group: Status Capsule (Wi-Fi, Volume, Battery, ThemeQuick, Settings)
        Rectangle {
            id: rightPill
            x: Math.round(w.width - width - w.edgeMargin)
            y: w.pillY
            width: Math.max(88, rightRow.implicitWidth + 10)
            height: w.pillH
            radius: 12
            color: w.isBezel ? Pal.card : "transparent"
            border.width: w.isBezel ? 1 : 0
            border.color: (w.openEdgeKind === "sound" || w.openEdgeKind === "themes" || w.settingsOpen) ? Pal.accent : Pal.cardBorder
            opacity: w.rightObscured ? 0 : 1
            onWidthChanged: w.syncWidths()
            Behavior on opacity { enabled: Cfg.motion; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
            Behavior on color { enabled: Cfg.motion; ColorAnimation { duration: 160 } }
            Behavior on border.color { enabled: Cfg.motion; ColorAnimation { duration: 160 } }

            Row {
                id: rightRow
                anchors.centerIn: parent
                spacing: 4

                // Wi-Fi + Volume + Battery status segment -> toggles Sound drawer
                Item {
                    id: sysSeg
                    width: sysInner.implicitWidth + 14
                    height: 20
                    anchors.verticalCenter: parent.verticalCenter

                    Rectangle {
                        anchors.fill: parent
                        radius: 10
                        color: Pal.chipHover
                        opacity: (!w.rightObscured && sysMa.containsMouse) ? 1 : 0
                        Behavior on opacity { enabled: Cfg.motion; NumberAnimation { duration: 120 } }
                    }

                    MouseArea {
                        id: sysMa
                        anchors.fill: parent
                        enabled: !w.rightObscured
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: w.hoverCluster(containsMouse, "sound", rightPill.x + rightPill.width / 2)
                onClicked: w.toggleCluster("sound", rightPill.x + rightPill.width / 2)
                    }

                    Row {
                        id: sysInner
                        anchors.centerIn: parent
                        spacing: 8

                        Icon {
                            size: 14
                            anchors.verticalCenter: parent.verticalCenter
                            name: Net.wifiOn ? "wifi" : "wifi-off"
                            color: Net.up ? Pal.text : Pal.muted
                        }

                        Item {
                            id: volItem
                            anchors.verticalCenter: parent.verticalCenter
                            width: volRow.implicitWidth
                            height: sysSeg.height
                            Row {
                                id: volRow
                                anchors.centerIn: parent
                                spacing: 4
                                Icon {
                                    size: 14
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: (Audio.muted || Audio.volume <= 0) ? "volume-mute" : "volume"
                                    color: Audio.muted ? Pal.muted : Pal.text
                                }
                                Text {
                                    visible: Audio.ready
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: Audio.muted ? "0%" : Math.round(Audio.volume * 100) + "%"
                                    color: Audio.muted ? Pal.muted : Pal.text
                                    textFormat: Text.PlainText
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    font.features: ({ "tnum": 1 })
                                    renderType: Text.NativeRendering
                                }
                            }
                            WheelHandler {
                                enabled: !w.rightObscured && Audio.ready
                                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                onWheel: e => {
                                    if (Math.abs(e.angleDelta.y) < 1) return;
                                    Audio.step(e.angleDelta.y > 0 ? 0.04 : -0.04);
                                }
                            }
                        }

                        Item {
                            id: batItem
                            visible: Power.ready
                            anchors.verticalCenter: parent.verticalCenter
                            width: batRow.implicitWidth
                            height: sysSeg.height
                            readonly property color batColor: Power.charging ? Pal.good : (Power.pct <= 15 ? Pal.bad : Pal.text)
                            Row {
                                id: batRow
                                anchors.centerIn: parent
                                spacing: 4
                                Icon {
                                    size: 14
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: Power.charging ? "bolt" : "battery"
                                    color: batItem.batColor
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: Power.pct + "%"
                                    color: batItem.batColor
                                    textFormat: Text.PlainText
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    font.features: ({ "tnum": 1 })
                                    renderType: Text.NativeRendering
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: 12
                    color: Pal.cardBorder
                }

                // Theme / Palette quick icon -> toggles ThemeQuick drawer
                Item {
                    id: themeBtn
                    readonly property bool active: w.openEdgeKind === "themes"
                    readonly property color iconCol: active ? Pal.accentText : (themeMa.containsMouse ? Pal.text : Pal.muted)
                    width: 22
                    height: 20
                    anchors.verticalCenter: parent.verticalCenter

                    Rectangle {
                        anchors.fill: parent
                        radius: 10
                        color: themeBtn.active ? Pal.accent : Pal.chipHover
                        opacity: themeBtn.active ? 1 : ((!w.rightObscured && themeMa.containsMouse) ? 1 : 0)
                        Behavior on opacity { enabled: Cfg.motion; NumberAnimation { duration: 120 } }
                        Behavior on color { enabled: Cfg.motion; ColorAnimation { duration: 140 } }
                    }

                    Item {
                        anchors.centerIn: parent
                        width: 14
                        height: 14
                        Shape {
                            width: 24
                            height: 24
                            scale: 14 / 24
                            transformOrigin: Item.TopLeft
                            preferredRendererType: Shape.CurveRenderer
                            ShapePath {
                                strokeColor: themeBtn.iconCol
                                strokeWidth: 1.9
                                fillColor: "transparent"
                                capStyle: ShapePath.RoundCap
                                joinStyle: ShapePath.RoundJoin
                                PathSvg { path: "M12 3a9 9 0 0 0 0 18c1.1 0 1.8-.8 1.8-1.8c0-.5-.2-.9-.5-1.3c-.3-.3-.4-.7-.4-1.2a1.7 1.7 0 0 1 1.7-1.7h2.1A4.3 4.3 0 0 0 21 10.7C21 6.3 17 3 12 3z M8.5 9.3a0.7 0.7 0 1 0 0 1.4a0.7 0.7 0 1 0 0-1.4z M12 6.8a0.7 0.7 0 1 0 0 1.4a0.7 0.7 0 1 0 0-1.4z M16 9.3a0.7 0.7 0 1 0 0 1.4a0.7 0.7 0 1 0 0-1.4z" }
                            }
                        }
                    }

                    MouseArea {
                        id: themeMa
                        anchors.fill: parent
                        enabled: !w.rightObscured
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: w.toggleCluster("themes", rightPill.x + rightPill.width / 2)
                    }
                }

                // Settings gear icon -> toggles Settings drawer
                Item {
                    id: settingsBtn
                    readonly property bool active: w.settingsOpen
                    readonly property color iconCol: active ? Pal.accentText : (settingsMa.containsMouse ? Pal.text : Pal.muted)
                    width: 22
                    height: 20
                    anchors.verticalCenter: parent.verticalCenter

                    Rectangle {
                        anchors.fill: parent
                        radius: 10
                        color: settingsBtn.active ? Pal.accent : Pal.chipHover
                        opacity: settingsBtn.active ? 1 : ((!w.rightObscured && settingsMa.containsMouse) ? 1 : 0)
                        Behavior on opacity { enabled: Cfg.motion; NumberAnimation { duration: 120 } }
                        Behavior on color { enabled: Cfg.motion; ColorAnimation { duration: 140 } }
                    }

                    Item {
                        anchors.centerIn: parent
                        width: 14
                        height: 14
                        Shape {
                            width: 24
                            height: 24
                            scale: 14 / 24
                            transformOrigin: Item.TopLeft
                            preferredRendererType: Shape.CurveRenderer
                            ShapePath {
                                strokeColor: settingsBtn.iconCol
                                strokeWidth: 1.9
                                fillColor: "transparent"
                                capStyle: ShapePath.RoundCap
                                joinStyle: ShapePath.RoundJoin
                                PathSvg { path: "M12 7a5 5 0 1 0 0 10a5 5 0 1 0 0-10z M12 10.5a1.5 1.5 0 1 0 0 3a1.5 1.5 0 1 0 0-3z M12 3.5v2.7 M12 17.8v2.7 M3.5 12h2.7 M17.8 12h2.7 M6 6l1.8 1.8 M16.2 16.2l1.8 1.8 M18 6l-1.8 1.8 M7.8 16.2l-1.8 1.8" }
                            }
                        }
                    }

                    MouseArea {
                        id: settingsMa
                        anchors.fill: parent
                        enabled: !w.rightObscured
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: w.toggleSettings()
                    }
                }
            }
        }
    }
}
