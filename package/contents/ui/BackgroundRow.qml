import QtQuick

AppRow {
    id: row

    required property string modelData
    signal dismiss()
    signal details(string key)

    readonly property var state_: source.stopping[modelData]

    app: source.apps[modelData]
    visible: app !== undefined
    icon: app ? app.icon : ""
    name: app ? app.name : ""
    note: state_ && state_.stuck ? "won't quit" : ""
    holdActions: state_ !== undefined || quit.confirming
    onClicked: { source.openApp(modelData); dismiss(); }

    IconButton {
        icon.name: "documentinfo-symbolic"
        text: "Details"
        onClicked: row.details(row.modelData)
    }
    QuitButton {
        id: quit
        implicitHeight: 26
        source: row.source
        key: row.modelData
    }
}
