import QtQuick
import org.kde.kirigami as Kirigami

// Segmented meter.
Row {
    id: bar
    property real fraction: 0
    property int cells: 24
    property color fill: Kirigami.Theme.highlightColor
    spacing: 2
    Repeater {
        model: bar.cells
        Rectangle {
            required property int index
            width: (bar.width - (bar.cells - 1) * bar.spacing) / bar.cells
            height: bar.height
            color: index < Math.round(bar.fraction * bar.cells) ? bar.fill : Qt.alpha(Kirigami.Theme.textColor, 0.14)
        }
    }
}
