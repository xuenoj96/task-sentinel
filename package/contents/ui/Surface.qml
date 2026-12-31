import QtQuick
import org.kde.kirigami as Kirigami

// Rounded panel that wraps its content.
Rectangle {
    default property alias content: inner.data
    property int padding: 6
    implicitHeight: inner.childrenRect.height + padding * 2
    radius: 12
    color: Qt.alpha(Kirigami.Theme.textColor, 0.05)
    Item {
        id: inner
        anchors { fill: parent; margins: parent.padding }
    }
}
