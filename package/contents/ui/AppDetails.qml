import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PC
import org.kde.kirigami as Kirigami

// The technical view of one app.
Flickable {
    id: page

    required property AppsSource source
    required property string key
    signal back()
    signal dismiss()

    readonly property var app: source.apps[key]
    readonly property var past: source.history[key] || { cpu: [], mem: [], vram: [] }
    readonly property var graphs: !app ? [] : [
        ["cpu", source.formatPercent(app.cpu), past.cpu, 5],
        ["mem", source.formatShort(app.memory), past.mem, 1],
        ["vram", source.formatShort(app.vram), past.vram, 1024]
    ]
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
        spacing: 8

        RowLayout {
            spacing: 8
            IconButton {
                icon.name: "go-previous-symbolic"
                text: "Back"
                onClicked: page.back()
                Component.onCompleted: forceActiveFocus()
            }
            Kirigami.Icon {
                source: page.app ? page.app.icon : ""
                fallback: "application-x-executable"
                Layout.preferredWidth: 22
                Layout.preferredHeight: 22
            }
            Mono {
                text: page.app ? page.app.name : ""
                font.bold: true
                Layout.fillWidth: true
            }
            PC.ToolButton {
                text: "Open"
                implicitHeight: 26
                onClicked: { page.source.openApp(page.key); page.dismiss(); }
            }
            QuitButton { implicitHeight: 26; source: page.source; key: page.key }
        }

        RowLayout {
            spacing: 8
            uniformCellSizes: true
            Repeater {
                model: 3
                Surface {
                    id: box
                    required property int index
                    readonly property var graph: page.graphs[index] || ["", "", [], 1]
                    Layout.fillWidth: true
                    Layout.preferredHeight: 58
                    clip: true
                    HistoryGraph {
                        x: 0
                        y: 20
                        width: box.width - 12
                        height: 26
                        values: box.graph[2]
                        minimumScale: box.graph[3]
                    }
                    Mono { x: 2; text: box.graph[0]; dim: true }
                    Mono { width: box.width - 14; text: box.graph[1]; font.bold: true; horizontalAlignment: Text.AlignRight }
                }
            }
        }

        Surface {
            padding: 10
            Layout.fillWidth: true
            GridLayout {
                width: parent.width
                columns: 2
                columnSpacing: 12
                rowSpacing: 2
                Repeater {
                    model: page.facts.length * 2
                    Mono {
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

        Surface {
            padding: 10
            Layout.fillWidth: true
            ColumnLayout {
                width: parent.width
                spacing: 3
                Repeater {
                    model: page.app ? Math.min(8, page.app.groups.length) : 0
                    RowLayout {
                        id: groupRow
                        required property int index
                        readonly property var group: (page.app ? page.app.groups[index] : null) || { role: "", count: 0, kb: 0, cpu: 0 }
                        spacing: 8
                        Mono {
                            text: groupRow.group.role + (groupRow.group.count > 1 ? " ×" + groupRow.group.count : "")
                            Layout.preferredWidth: 150
                        }
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 4
                            radius: 2
                            color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
                            Rectangle {
                                height: parent.height
                                radius: 2
                                width: page.app ? parent.width * Math.min(1, groupRow.group.kb / Math.max(1, page.app.memory)) : 0
                                color: Kirigami.Theme.highlightColor
                            }
                        }
                        Mono {
                            text: page.source.formatShort(groupRow.group.kb)
                            horizontalAlignment: Text.AlignRight
                            Layout.preferredWidth: 44
                        }
                        Mono {
                            text: page.source.formatPercent(groupRow.group.cpu)
                            dim: true
                            horizontalAlignment: Text.AlignRight
                            Layout.preferredWidth: 40
                        }
                    }
                }
            }
        }
    }
}
