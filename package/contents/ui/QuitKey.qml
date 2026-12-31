import QtQuick

// Quit, confirm, wait, and offer to force it only if the app stays.
Key {
    id: button

    required property AppsSource source
    required property string appKey
    property bool confirming: false
    readonly property var stopState: source.stopping[appKey]
    readonly property bool waiting: stopState !== undefined && !stopState.stuck

    enabled: !waiting
    on: confirming || stopState !== undefined
    text: waiting ? "quitting…" : stopState ? "force quit" : confirming ? "really quit?" : "quit"
    onAppKeyChanged: confirming = false
    onClicked: {
        if (stopState) {
            source.stopApp(appKey, true);
        } else if (confirming) {
            confirming = false;
            source.stopApp(appKey, false);
        } else {
            confirming = true;
        }
    }

    Timer { running: button.confirming; interval: 4000; onTriggered: button.confirming = false }
}
