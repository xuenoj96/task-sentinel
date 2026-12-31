import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import org.kde.plasma.components as PC
import org.kde.kirigami as Kirigami

Item {
    id: view

    required property AppsSource source
    property string detailKey: ""
    property bool showPercent: true
    signal dismiss()
    signal unitToggled()

    readonly property int gap: 8
    readonly property var system: source.system
    readonly property var gpu: system ? system.gpu : null
    readonly property string unitHint: showPercent ? "Click to show GB" : "Click to show percent"

    // Fits the content, within reason. The size is fixed because Plasma would otherwise
    // restore whatever popup size it saved earlier, too small or too big.
    readonly property int wantedHeight: gap * 2 + (details.item ? details.item.implicitHeight
                                                                 : top.implicitHeight + gap + list.implicitHeight)
    readonly property int fittedHeight: Math.max(160, Math.min(wantedHeight, 600,
                                                               Screen.height > 0 ? Screen.height * 0.8 : 600))
    Layout.minimumWidth: 460
    Layout.preferredWidth: 460
    Layout.maximumWidth: 460
    Layout.minimumHeight: fittedHeight
    Layout.preferredHeight: fittedHeight
    Layout.maximumHeight: fittedHeight
    implicitWidth: 460
    implicitHeight: fittedHeight

    function share(used, total) { return total > 0 ? 100 * used / total : 0; }

    Connections {
        target: view.source
        function onLiveChanged() {
            if (!view.source.live) {
                view.detailKey = "";
                flick.contentY = 0;
            }
        }
    }

    Loader {
        id: details
        anchors { fill: parent; margins: view.gap }
        active: view.detailKey !== ""
        sourceComponent: AppDetails {
            source: view.source
            key: view.detailKey
            // Deferred, because this destroys the page that is asking.
            onBack: Qt.callLater(() => view.detailKey = "")
            onDismiss: view.dismiss()
        }
    }

    ColumnLayout {
        id: top
        visible: view.detailKey === ""
        anchors { top: parent.top; left: parent.left; right: parent.right; margins: view.gap }
        spacing: view.gap

        Surface {
            padding: 10
            Layout.fillWidth: true
            GridLayout {
                width: parent.width
                columns: 2
                columnSpacing: 20
                rowSpacing: 6
                uniformCellWidths: true
                Meter {
                    title: "cpu"
                    percent: view.system ? view.system.cpu || 0 : 0
                    value: view.system ? view.source.formatPercent(view.system.cpu) : "–"
                    hint: view.system ? view.system.cores + " CPU threads, load " + view.system.load : ""
                    Layout.fillWidth: true
                }
                Meter {
                    title: "ram"
                    percent: view.system ? view.share(view.system.ram, view.system.ramTotal) : 0
                    value: view.system ? view.source.formatUsage(view.system.ram, view.system.ramTotal, view.showPercent) : "–"
                    hint: view.system ? view.source.formatMemory(view.system.ram) + " of " + view.source.formatMemory(view.system.ramTotal)
                                        + ", plus " + view.source.formatMemory(view.system.swap) + " in swap. " + view.unitHint : ""
                    clickable: true
                    onClicked: view.unitToggled()
                    Layout.fillWidth: true
                }
                Meter {
                    title: "gpu"
                    visible: view.gpu !== null && view.gpu.busy !== null
                    percent: view.gpu ? view.gpu.busy || 0 : 0
                    value: view.gpu ? Math.round(view.gpu.busy) + "%" : "–"
                    hint: "How busy the graphics card is"
                    Layout.fillWidth: true
                }
                Meter {
                    title: "vram"
                    visible: view.gpu !== null
                    percent: view.gpu ? view.share(view.gpu.vram, view.gpu.vramTotal) : 0
                    value: view.gpu ? view.source.formatUsage(view.gpu.vram, view.gpu.vramTotal, view.showPercent) : "–"
                    hint: view.gpu ? view.source.formatMemory(view.gpu.vram) + " of " + view.source.formatMemory(view.gpu.vramTotal)
                                     + ". " + view.unitHint : ""
                    clickable: true
                    onClicked: view.unitToggled()
                    Layout.fillWidth: true
                }
            }
        }

        Mono {
            visible: view.source.error !== ""
            text: view.source.error
            color: Kirigami.Theme.negativeTextColor
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }
    }

    Flickable {
        id: flick
        visible: view.detailKey === ""
        anchors {
            top: top.bottom; left: parent.left; right: parent.right; bottom: parent.bottom
            margins: view.gap
        }
        clip: true
        contentWidth: width
        contentHeight: list.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        PC.ScrollBar.vertical: PC.ScrollBar { id: bar }

        Surface {
            id: list
            padding: 4
            width: flick.width - (implicitHeight > flick.height + 1 ? bar.width : 0)

            ColumnLayout {
                width: parent.width
                spacing: 1

                RowLayout {
                    spacing: 0
                    Layout.leftMargin: 10
                    Layout.rightMargin: 6
                    Mono {
                        text: "windows " + view.source.count
                        dim: true
                        Layout.fillWidth: true
                    }
                    IconButton {
                        implicitHeight: 22
                        icon.name: "window-minimize-symbolic"
                        text: "Minimize all"
                        enabled: view.source.count > 0
                        onClicked: { view.source.minimizeAll(); view.dismiss(); }
                    }
                    Repeater {
                        model: ["cpu", "mem", "vram"]
                        Mono {
                            required property string modelData
                            text: modelData
                            dim: true
                            horizontalAlignment: Text.AlignRight
                            Layout.preferredWidth: 48
                        }
                    }
                }
                Repeater {
                    model: view.source.tasks
                    delegate: WindowRow {
                        source: view.source
                        Layout.fillWidth: true
                        onDismiss: view.dismiss()
                        onDetails: key => view.detailKey = key
                    }
                }

                Mono {
                    visible: view.source.backgroundKeys.length > 0
                    text: "background " + view.source.backgroundKeys.length
                    dim: true
                    Layout.leftMargin: 10
                    Layout.topMargin: 6
                    Layout.bottomMargin: 2
                }
                Repeater {
                    model: view.source.backgroundKeys
                    delegate: BackgroundRow {
                        source: view.source
                        Layout.fillWidth: true
                        onDismiss: view.dismiss()
                        onDetails: key => view.detailKey = key
                    }
                }
            }
        }
    }
}
