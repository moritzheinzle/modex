pragma Singleton
import QtQuick
import Quickshell

// The only way services and the interface talk: signals up, properties down. Services know nothing about the UI.
Singleton {
    id: root
    // what happened (the interface decides how it looks)
    signal gauge(string kind, real value)           // volume | brightness | battery  (0..1)
    signal notice(string text, string sub)          // short plain event (workspace, theme ...)
    signal notification(var item)                   // a new notification arrived
    signal answerReady()
    signal timerDone(string label)
    signal dropped(var urls)
    // what the interface currently needs (services start lazily and stop polling when false)
    property string settingsPage: "shell"           // which page the settings drop shows
    property bool wantBrightness: false
    property bool wantNetwork: false
    property bool wantBluetooth: false
    property bool wantMedia: false
    property bool wantPosition: false
    property bool paused: false                     // pointer rests on a transient panel
    property bool toastShown: false
}
