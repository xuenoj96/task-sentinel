import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import org.kde.plasma.components as PC
import org.kde.kirigami as Kirigami

FocusScope {
    id: view

    required property AppsSource source
    property string detailKey: ""
    signal dismiss()

    readonly property int pad: 12
    readonly property var system: source.system
    readonly property var gpu: system ? system.gpu : null
    readonly property var net: system ? system.net : null

    // Fits the content, within reason. The size is fixed because Plasma would otherwise
    // restore whatever popup size it saved earlier, too small or too big.
    readonly property int wantedHeight: pad * 2 + (details.item ? details.item.implicitHeight : home.implicitHeight)
    readonly property int fittedHeight: Math.max(200, Math.min(wantedHeight, Screen.height > 0 ? Screen.height * 0.8 : 900))
    Layout.minimumWidth: 440
    Layout.preferredWidth: 440
    Layout.maximumWidth: 440
    Layout.minimumHeight: fittedHeight
    Layout.preferredHeight: fittedHeight
    Layout.maximumHeight: fittedHeight
    implicitWidth: 440
    implicitHeight: fittedHeight

    focus: true
    Keys.onEscapePressed: dismiss()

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
        anchors { fill: parent; margins: view.pad }
        active: view.detailKey !== ""
        sourceComponent: AppDetails {
            source: view.source
            key: view.detailKey
            // Deferred, because this destroys the page that is asking.
            onBack: Qt.callLater(() => view.detailKey = "")
            onDismiss: view.dismiss()
        }
    }

    Flickable {
        id: flick
        visible: view.detailKey === ""
        anchors { fill: parent; margins: view.pad }
        clip: true
        contentWidth: width
        contentHeight: home.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        PC.ScrollBar.vertical: PC.ScrollBar { id: bar }

        ColumnLayout {
            id: home
            width: flick.width - (implicitHeight > flick.height + 1 ? bar.width : 0)
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 2
                Layout.rightMargin: 2
                T { text: "task sentinel"; font.bold: true; font.pixelSize: 14; color: Kirigami.Theme.highlightColor }
                Item { Layout.fillWidth: true }
                T { text: view.system ? "up " + view.source.formatDuration(view.system.uptime) : ""; font.bold: true }
            }

            T {
                visible: view.source.error !== ""
                text: view.source.error
                color: Kirigami.Theme.negativeTextColor
                elide: Text.ElideNone
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }

            Box {
                Layout.fillWidth: true
                title: "system"
                note: view.system ? "load " + view.system.load : ""
                ColumnLayout {
                    width: parent.width
                    spacing: 6
                    Stat {
                        Layout.fillWidth: true
                        label: "cpu"
                        percent: view.system ? view.system.cpu || 0 : 0
                        extra: view.system ? view.source.formatTemperature(view.system.temp) : ""
                        hot: view.system !== null && view.system.temp >= 90
                    }
                    Stat {
                        Layout.fillWidth: true
                        visible: view.gpu !== null && view.gpu.busy !== null
                        label: "gpu"
                        percent: view.gpu ? view.gpu.busy || 0 : 0
                        extra: view.gpu ? view.source.formatTemperature(view.gpu.temp) : ""
                        hot: view.gpu !== null && view.gpu.temp >= 90
                    }
                    Stat {
                        Layout.fillWidth: true
                        label: "ram"
                        percent: view.system ? view.share(view.system.ram, view.system.ramTotal) : 0
                        extra: view.system ? view.source.formatMemory(view.system.ram) : ""
                    }
                    Stat {
                        Layout.fillWidth: true
                        visible: view.gpu !== null
                        label: "vram"
                        percent: view.gpu ? view.share(view.gpu.vram, view.gpu.vramTotal) : 0
                        extra: view.gpu ? view.source.formatMemory(view.gpu.vram) : ""
                    }
                }
            }

            Box {
                Layout.fillWidth: true
                visible: view.net !== null
                title: "network"
                note: !view.net ? "" : view.net.name + (view.net.band ? "  " + view.net.band : "")
                    + (view.net.signal !== null ? "  " + view.net.signal + " dBm" : view.net.speed ? "  " + view.net.speed + " Mb/s" : "")
                ColumnLayout {
                    width: parent.width
                    spacing: 6
                    NetMeter {
                        Layout.fillWidth: true
                        label: "down"
                        rates: view.source.network.down
                        value: view.source.formatRate(view.source.downRate)
                    }
                    NetMeter {
                        Layout.fillWidth: true
                        label: "up"
                        rates: view.source.network.up
                        value: view.source.formatRate(view.source.upRate)
                        scale: true
                    }
                    RowLayout {
                        id: who
                        readonly property var talker: view.source.talker
                        Layout.fillWidth: true
                        spacing: 8
                        T { text: "top"; dim: true; Layout.preferredWidth: 30 }
                        T {
                            text: !who.talker ? "–" : who.talker.kind === "app" ? who.talker.name
                                : who.talker.kind === "other" ? "other traffic" : "all quiet"
                            font.bold: who.talker !== null && who.talker.kind === "app"
                            dim: !font.bold
                            Layout.fillWidth: true
                        }
                        T {
                            visible: who.talker !== null && who.talker.kind !== "quiet"
                            text: who.talker ? view.source.formatRate(who.talker.rate) : ""
                            horizontalAlignment: Text.AlignRight
                            Layout.preferredWidth: 102
                        }
                    }
                }
            }

            Box {
                Layout.fillWidth: true
                title: "windows"
                note: String(view.source.count)
                ColumnLayout {
                    width: parent.width
                    spacing: 2
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Key {
                            implicitHeight: 22
                            text: "minimize all"
                            opacity: hot ? 1 : 0.65
                            enabled: view.source.count > 0
                            onClicked: { view.source.minimizeAll(); view.dismiss(); }
                        }
                        Item { Layout.fillWidth: true }
                        RowLayout {
                            Layout.preferredWidth: 152
                            Layout.maximumWidth: 152
                            Layout.rightMargin: 8
                            spacing: 0
                            Repeater {
                                model: ["cpu", "mem", "vram"]
                                T {
                                    required property string modelData
                                    text: modelData
                                    dim: true
                                    font.pixelSize: 11
                                    horizontalAlignment: Text.AlignRight
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                }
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
                }
            }

            Box {
                Layout.fillWidth: true
                visible: view.source.backgroundKeys.length > 0
                title: "background"
                note: String(view.source.backgroundKeys.length)
                ColumnLayout {
                    width: parent.width
                    spacing: 2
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
}
