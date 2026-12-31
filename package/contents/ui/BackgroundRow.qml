import QtQuick

AppRow {
    id: row

    required property string modelData
    signal dismiss()
    signal details(string key)

    readonly property var stopState: source.stopping[modelData]
    readonly property bool stuck: stopState !== undefined && stopState.stuck

    app: source.apps[modelData]
    visible: app !== undefined
    icon: app ? app.icon : ""
    name: app ? app.name : ""
    note: stuck ? "won't quit" : ""
    tooltip: stuck ? "It may be asking you to save. Forcing it loses unsaved work." : ""
    holdActions: stopState !== undefined || quit.confirming
    onClicked: { source.openApp(modelData); dismiss(); }

    Key {
        implicitHeight: 24
        text: "info"
        Accessible.name: "Details"
        onClicked: row.details(row.modelData)
    }
    QuitKey {
        id: quit
        implicitHeight: 24
        source: row.source
        appKey: row.modelData
    }
}
