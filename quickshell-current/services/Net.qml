pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../core"

// Wi-Fi state from `nmcli monitor` (events); the list of networks is read only while the panel shows it.
Singleton {
    id: root
    property bool ready: false
    property string reason: "Looking for NetworkManager"
    property bool up: false
    property string kind: ""
    property string name: ""
    property bool wifiOn: true
    property var networks: []
    property string error: ""
    readonly property bool scanning: ls.running
    readonly property bool fake: Quickshell.env("MODEX_TEST") === "1"
    function refresh() { if (fake) { ready = true; reason = ""; up = true; kind = "wifi"; name = "Sample Home"; return; } st.running = true; }
    Component.onCompleted: refresh()
    Process {
        id: st
        command: ["sh", "-c", "nmcli -t -e no -f TYPE,STATE,CONNECTION dev; echo '--'; nmcli radio wifi"]
        stdout: StdioCollector { onStreamFinished: {
            const parts = text.split("--\n"); let u = false, k = "", n = "";
            for (const l of (parts[0] || "").split("\n")) { const f = l.split(":"); if ((f[0] === "wifi" || f[0] === "ethernet") && f[1] === "connected") { u = true; if (k !== "ethernet") { k = f[0]; n = f.slice(2).join(":"); } } }
            root.up = u; root.kind = k; root.name = n; root.wifiOn = (parts[1] || "").trim() === "enabled"; root.ready = (parts[0] || "").trim().length > 0; root.reason = root.ready ? "" : "NetworkManager is not running";
        } }
        onExited: code => { if (code !== 0) { root.ready = false; root.reason = "nmcli is not available"; } }
    }
    Timer { id: deb; interval: 400; onTriggered: root.refresh() }
    Process { command: ["nmcli", "monitor"]; running: !root.fake; stdout: SplitParser { onRead: l => deb.restart() } }
    function scan() {
        if (fake) { networks = wifiOn ? [{ ssid: "Sample Home", signal: 82, secure: true, active: true }, { ssid: "Sample Cafe", signal: 55, secure: false, active: false }] : []; return; }
        if (!wifiOn) { networks = []; return; }
        ls.running = true;
    }
    Connections { target: Bus; function onWantNetworkChanged() { if (Bus.wantNetwork) root.scan(); } }
    Process {
        id: ls
        command: ["nmcli", "-t", "-e", "no", "-f", "IN-USE,SIGNAL,SECURITY,SSID", "dev", "wifi", "list"]
        stdout: StdioCollector { onStreamFinished: {
            const seen = {}, out = [];
            for (const l of text.split("\n")) {
                const f = l.split(":"); if (f.length < 4) continue;
                const ssid = f.slice(3).join(":");
                if (ssid === "" || seen[ssid]) continue;
                seen[ssid] = 1;
                out.push({ ssid: ssid.slice(0, 64), signal: parseInt(f[1], 10) || 0, secure: f[2] !== "" && f[2] !== "--", active: f[0] === "*" });
            }
            root.networks = out.sort((a, b) => (b.active - a.active) || (b.signal - a.signal)).slice(0, 8);
        } }
    }
    Timer { id: rescanT; interval: 800; onTriggered: { root.refresh(); if (Bus.wantNetwork && root.wifiOn) root.scan(); } }
    Process {
        id: setp
        stderr: StdioCollector { onStreamFinished: { const e = text.trim(); if (e !== "") root.error = e.slice(0, 140); } }
        onExited: code => { if (code === 0) root.error = ""; rescanT.restart(); }
    }
    function setWifi(on) {
        error = "";
        wifiOn = !!on;
        if (!wifiOn) networks = [];
        if (fake) { scan(); return; }
        setp.command = ["nmcli", "radio", "wifi", wifiOn ? "on" : "off"];
        setp.running = true;
    }
    // open networks only; a secured one needs a saved connection (no password is typed here)
    function connect(ssid) {
        if (!ssid) return;
        error = "";
        if (fake) { networks = networks.map(n => Object.assign({}, n, { active: n.ssid === ssid })); name = ssid; up = true; return; }
        setp.command = ["nmcli", "dev", "wifi", "connect", ssid];
        setp.running = true;
    }
}
