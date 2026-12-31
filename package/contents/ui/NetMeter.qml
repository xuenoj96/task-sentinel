import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// One direction of traffic, lined up with the meters of the system box. Every four cells are
// ten times faster, so a web page and a big download both show. The faint cell is the recent peak.
RowLayout {
    id: meter
    property string label
    property string value
    property var rates: []      // bytes per second, newest last
    property bool scale: false  // print the speeds under the meter
    readonly property int cells: 24
    readonly property int lit: cellsFor(rates.length ? Math.max(...rates.slice(-2)) : 0)
    readonly property int peak: cellsFor(Math.max(0, ...rates))
    spacing: 8
    Accessible.role: Accessible.StaticText
    Accessible.name: label + " " + value

    function cellsFor(rate) {
        return rate < 1000 ? 0 : Math.min(cells, 1 + Math.floor(4 * Math.log10(rate / 1000)));
    }

    T { text: meter.label; dim: true; Layout.preferredWidth: 30; Layout.alignment: Qt.AlignTop }
    Item {
        Layout.fillWidth: true
        implicitHeight: meter.scale ? 28 : 16
        Row {
            id: row
            y: 4
            width: parent.width
            height: 8
            spacing: 2
            Repeater {
                model: meter.cells
                Rectangle {
                    required property int index
                    width: (row.width - (meter.cells - 1) * row.spacing) / meter.cells
                    height: row.height
                    color: index < meter.lit ? Kirigami.Theme.highlightColor
                        : index === meter.peak - 1 ? Qt.alpha(Kirigami.Theme.highlightColor, 0.5)
                        : Qt.alpha(Kirigami.Theme.textColor, 0.14)
                }
            }
        }
        Repeater {
            model: meter.scale ? ["1k", "10k", "100k", "1M", "10M", "100M"] : []
            T {
                required property int index
                required property string modelData
                x: index * (row.width + row.spacing) / 6
                y: 15
                text: modelData
                dim: true
                font.pixelSize: 10
            }
        }
    }
    T {
        text: meter.value
        font.bold: true
        horizontalAlignment: Text.AlignRight
        Layout.preferredWidth: 102
        Layout.alignment: Qt.AlignTop
    }
}
