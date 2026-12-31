import QtQuick
import org.kde.kirigami as Kirigami

// Clickable text button. Inverts on hover, as a selected TUI row does.
Rectangle {
    id: key
    property string text
    property bool on: false
    property int align: Text.AlignHCenter
    property alias font: label.font
    signal clicked()

    readonly property bool hovered: hover.containsMouse
    readonly property bool hot: enabled && (hover.containsMouse || activeFocus)
    implicitWidth: label.implicitWidth + 16
    implicitHeight: 26
    radius: 2
    opacity: enabled ? 1 : 0.4
    color: hot ? Kirigami.Theme.highlightColor : on ? Qt.alpha(Kirigami.Theme.highlightColor, 0.18) : "transparent"

    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: clicked()
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Keys.onSpacePressed: clicked()

    T {
        id: label
        anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
        horizontalAlignment: key.align
        text: key.text
        color: key.hot ? Kirigami.Theme.backgroundColor : key.on ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
    }
    MouseArea { id: hover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: key.clicked() }
}
