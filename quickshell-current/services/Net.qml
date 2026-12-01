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
    readonly property bool fake: Quickshell.env("MODEX_TEST") === "1"
    function refresh() { if (fake) { ready = true; reason = ""; up = true; kind = "wifi"; name = "Sample Home"; return; } st.running = true; }
    Component.onCompleted: refresh()
    Process {
        id: st
        command: ["sh", "-c", "nmcli -t -e no -f TYPE,STATE,CONNECTION dev; echo '--'; nmcli radio wifi"]
        stdout: StdioCollector { onStreamFinished: {
            const parts = text.split("--\n"); let u = false, k = "", n = "";
            for (const l of (parts[0] || "").split("\n")) { const f = l.split(":"); if ((f[0] === "wifi" || f[0] === "ethernet") && f[1] === "connected") { u = true; if (k !== "ethernet") { k = f[0]; n = f.slice(2).join(":"); } } }
            root.up = u; root.kind = k; root.name = n; root.wifiOn = (parts[1] || "").trim() === "enabled"; root.ready = parts[0].length > 0; root.reason = root.ready ? "" : "NetworkManager is not running";
        } }
        onExited: code => { if (code !== 0) { root.ready = false; root.reason = "nmcli is not available"; } }
    }
    Timer { id: deb; interval: 400; onTriggered: root.refresh() }
    Process { command: ["nmcli", "monitor"]; running: !root.fake; stdout: SplitParser { onRead: l => deb.restart() } }
    function scan() {
        if (fake) { networks = [{ ssid: "Sample Home", signal: 82, secure: true, active: true }, { ssid: "Sample Cafe", signal: 55, secure: false, active: false }]; return; }
        ls.running = true;
    }
    Connections { target: Bus; function onWantNetworkChanged() { if (Bus.wantNetwork) root.scan(); } }
    Process {
        id: ls
        command: ["nmcli", "-t", "-e", "no", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "dev", "wifi", "list"]
        stdout: StdioCollector { onStreamFinished: {
            const seen = {}, out = [];
            for (const l of text.split("\n")) { const f = l.split(":"); if (f.length < 4 || f[1] === "" || seen[f[1]]) continue; seen[f[1]] = 1;
                out.push({ ssid: f[1].slice(0, 64), signal: parseInt(f[2]) || 0, secure: f[3] !== "" && f[3] !== "--", active: f[0] === "*" }); }
            root.networks = out.sort((a, b) => (b.active - a.active) || (b.signal - a.signal)).slice(0, 8);
        } }
    }
    Process { id: setp; stderr: StdioCollector { onStreamFinished: root.error = text.trim().slice(0, 140) } }
    function setWifi(on) { if (fake) { wifiOn = on; return; } setp.command = ["nmcli", "radio", "wifi", on ? "on" : "off"]; setp.running = true; wifiOn = on; }
    // open networks only; a secured one needs a saved connection (no password is typed here)
    function connect(ssid) { if (fake) return; error = ""; setp.command = ["nmcli", "dev", "wifi", "connect", ssid]; setp.running = true; }
}
