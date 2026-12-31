import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PC

// The technical view of one app.
Flickable {
    id: page

    required property AppsSource source
    required property string key
    signal back()
    signal dismiss()

    readonly property var app: source.apps[key]
    readonly property var past: source.history[key] || { cpu: [], mem: [], vram: [] }
    readonly property var facts: !app ? [] : [
        ["uptime", source.formatDuration(app.uptime)],
        ["memory", source.formatShort(app.ram) + " ram" + (app.swap >= 1024 ? " + " + source.formatShort(app.swap) + " swap" : "")],
        ["procs", app.pids.length + " / " + app.threads + " threads"],
        ["pid", String(app.mainPid)],
        ["exe", app.program],
        ["unit", app.units.join("\n")]
    ]
    // The app quit, by us or by itself.
    onAppChanged: if (!app) back()
    Keys.onEscapePressed: back()

    implicitHeight: column.implicitHeight
    clip: true
    contentWidth: width
    contentHeight: column.implicitHeight
    boundsBehavior: Flickable.StopAtBounds
    PC.ScrollBar.vertical: PC.ScrollBar { id: bar }

    ColumnLayout {
        id: column
        width: page.width - (page.contentHeight > page.height + 1 ? bar.width : 0)
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 0
            Key { text: "‹ back"; onClicked: page.back(); Component.onCompleted: forceActiveFocus() }
            Item { Layout.fillWidth: true }
            Key { text: "open"; onClicked: { page.source.openApp(page.key); page.dismiss(); } }
            QuitKey { source: page.source; appKey: page.key }
        }

        Box {
            Layout.fillWidth: true
            title: page.app ? page.app.name.toLowerCase() : ""
            RowLayout {
                width: parent.width
                spacing: 16
                uniformCellSizes: true
                Trace {
                    Layout.fillWidth: true
                    label: "cpu"
                    value: page.app ? page.source.formatPercent(page.app.cpu) : ""
                    values: page.past.cpu
                    minimumScale: 5
                }
                Trace {
                    Layout.fillWidth: true
                    label: "mem"
                    value: page.app ? page.source.formatShort(page.app.memory) : ""
                    values: page.past.mem
                }
                Trace {
                    Layout.fillWidth: true
                    label: "vram"
                    value: page.app ? page.source.formatShort(page.app.vram) : ""
                    values: page.past.vram
                    minimumScale: 1024
                }
            }
        }

        Box {
            Layout.fillWidth: true
            title: "process"
            GridLayout {
                width: parent.width
                columns: 2
                columnSpacing: 12
                rowSpacing: 4
                Repeater {
                    model: page.facts.length * 2
                    T {
                        required property int index
                        text: { const f = page.facts[Math.floor(index / 2)]; return f ? f[index % 2] : ""; }
                        dim: index % 2 === 0
                        elide: Text.ElideNone
                        wrapMode: dim ? Text.NoWrap : Text.WrapAnywhere
                        Layout.fillWidth: !dim
                        Layout.alignment: Qt.AlignTop
                    }
                }
            }
        }

        Box {
            Layout.fillWidth: true
            title: "parts"
            ColumnLayout {
                width: parent.width
                spacing: 6
                Repeater {
                    model: page.app ? Math.min(8, page.app.groups.length) : 0
                    RowLayout {
                        id: part
                        required property int index
                        readonly property var group: (page.app ? page.app.groups[index] : null) || { role: "", count: 0, kb: 0, cpu: 0 }
                        spacing: 8
                        T {
                            text: part.group.role + (part.group.count > 1 ? " ×" + part.group.count : "")
                            Layout.preferredWidth: 140
                        }
                        Bar {
                            Layout.fillWidth: true
                            height: 8
                            cells: 16
                            fraction: page.app ? part.group.kb / Math.max(1, page.app.memory) : 0
                        }
                        T {
                            text: page.source.formatShort(part.group.kb)
                            horizontalAlignment: Text.AlignRight
                            Layout.preferredWidth: 40
                        }
                        T {
                            text: page.source.formatPercent(part.group.cpu)
                            dim: true
                            horizontalAlignment: Text.AlignRight
                            Layout.preferredWidth: 38
                        }
                    }
                }
            }
        }
    }
}
