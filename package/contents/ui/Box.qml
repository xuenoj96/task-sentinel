import QtQuick
import org.kde.kirigami as Kirigami

// A bordered section whose title sits in the top border, like a TUI frame.
Item {
    id: box
    property string title
    property string note
    default property alias content: inner.data
    implicitHeight: inner.childrenRect.height + 30

    readonly property color line: Qt.alpha(Kirigami.Theme.textColor, 0.25)

    // Border drawn in pieces, leaving gaps for the titles, so it works on a translucent popup.
    component Line: Rectangle { color: box.line }
    Line { x: 0; y: 8; width: 1; height: box.height - 8 }
    Line { x: box.width - 1; y: 8; width: 1; height: box.height - 8 }
    Line { x: 1; y: box.height - 1; width: box.width - 2; height: 1 }
    Line { x: 1; y: 8; width: 9; height: 1 }
    Line {
        x: titleText.x + titleText.width + 6; y: 8; height: 1
        width: (noteText.visible ? noteText.x - 6 : box.width - 1) - x
    }
    Line { visible: noteText.visible; x: box.width - 10; y: 8; width: 9; height: 1 }
    T { id: titleText; x: 16; height: 16; text: box.title; color: Kirigami.Theme.highlightColor; font.bold: true }
    T {
        id: noteText
        visible: box.note !== ""
        x: box.width - width - 16; height: 16
        width: Math.min(implicitWidth, 230)
        text: box.note; dim: true; font.pixelSize: 11
    }
    Item {
        id: inner
        anchors { fill: parent; topMargin: 19; leftMargin: 12; rightMargin: 12; bottomMargin: 11 }
    }
}
