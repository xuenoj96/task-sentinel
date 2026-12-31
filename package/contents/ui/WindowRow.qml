import QtQuick

AppRow {
    id: row

    required property int index
    required property var model
    signal dismiss()
    signal details(string key)

    readonly property string key: source.keyForWindow(model.AppPid, model.AppId)
    readonly property string windowTitle: String(model.display || "")
    readonly property bool minimized: model.IsMinimized === true

    visible: model.IsWindow === true
    app: source.apps[key]
    icon: model.decoration
    name: String(model.AppName || windowTitle)
    tooltip: windowTitle === name ? "" : windowTitle
    faded: minimized
    current: !minimized && source.lastActive !== "" && source.windowKey(model.WinIdList) === source.lastActive
    onClicked: { source.activate(index); dismiss(); }

    Key {
        implicitHeight: 24
        text: "info"
        Accessible.name: "Details"
        visible: row.app !== undefined
        onClicked: row.details(row.key)
    }
    Key {
        implicitHeight: 24
        text: row.minimized ? "show" : "min"
        Accessible.name: row.minimized ? "Restore" : "Minimize"
        enabled: row.model.IsMinimizable === true
        onClicked: row.source.toggleMinimized(row.index)
    }
    Key {
        implicitHeight: 24
        text: "close"
        Accessible.name: "Close window"
        enabled: row.model.IsClosable === true
        onClicked: row.source.close(row.index)
    }
}
