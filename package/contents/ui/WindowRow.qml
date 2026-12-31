import QtQuick
import org.kde.kirigami as Kirigami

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

    IconButton {
        icon.name: "documentinfo-symbolic"
        text: "Details"
        visible: row.app !== undefined
        onClicked: row.details(row.key)
    }
    IconButton {
        icon.name: row.minimized ? "window-restore-symbolic" : "window-minimize-symbolic"
        text: row.minimized ? "Restore" : "Minimize"
        enabled: row.model.IsMinimizable === true
        onClicked: row.source.toggleMinimized(row.index)
    }
    IconButton {
        icon.name: "window-close-symbolic"
        text: "Close window"
        enabled: row.model.IsClosable === true
        onClicked: row.source.close(row.index)
    }
}
