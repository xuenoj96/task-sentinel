import QtQuick

// A labelled number with its recent history underneath.
Item {
    id: trace
    property string label
    property string value
    property alias values: graph.values
    property alias minimumScale: graph.minimumScale
    implicitHeight: 54
    Accessible.role: Accessible.StaticText
    Accessible.name: label + " " + value

    T { id: name; text: trace.label; dim: true }
    T {
        anchors { left: name.right; leftMargin: 6; right: parent.right }
        text: trace.value
        font.bold: true
        horizontalAlignment: Text.AlignRight
    }
    HistoryGraph {
        id: graph
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 32
    }
}
