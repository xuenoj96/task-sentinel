import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// One reading: label, meter, percent and an extra value.
RowLayout {
    id: stat
    property string label
    property real percent: 0
    property string extra
    property bool hot: false
    spacing: 8
    Accessible.role: Accessible.StaticText
    Accessible.name: label + " " + Math.round(percent) + "% " + extra

    T { text: stat.label; dim: true; Layout.preferredWidth: 30 }
    Bar {
        Layout.fillWidth: true
        height: 8
        cells: 24
        fraction: stat.percent / 100
        fill: stat.percent >= 90 ? Kirigami.Theme.negativeTextColor
            : stat.percent >= 75 ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.highlightColor
    }
    T { text: Math.round(stat.percent) + "%"; Layout.preferredWidth: 34; horizontalAlignment: Text.AlignRight }
    T {
        text: stat.extra
        dim: !stat.hot
        color: stat.hot ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
        Layout.preferredWidth: 60
        horizontalAlignment: Text.AlignRight
    }
}
