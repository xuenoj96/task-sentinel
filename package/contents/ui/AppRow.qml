import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PC
import org.kde.kirigami as Kirigami

// One line of the list. The numbers make way for buttons while it is hovered or focused.
Rectangle {
    id: row

    required property AppsSource source
    property var app
    property var icon
    property string name
    property string note      // short status after the name, normally empty
    property string tooltip
    property bool faded: false
    property bool current: false
    property bool holdActions: false
    property bool reveal: hover.hovered || activeFocus || actionBox.activeFocus || holdActions
    default property alias actions: actionRow.data
    signal clicked()

    implicitHeight: 32
    radius: 8
    color: current ? Qt.alpha(Kirigami.Theme.highlightColor, 0.2)
                   : Qt.alpha(Kirigami.Theme.textColor, reveal ? 0.08 : 0)
    border.width: activeFocus ? 1 : 0
    border.color: Kirigami.Theme.highlightColor

    activeFocusOnTab: true
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Keys.onSpacePressed: clicked()
    Accessible.role: Accessible.Button
    Accessible.name: [name, note, tooltip].filter(t => t).join(", ")
    Accessible.onPressAction: clicked()

    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: row.clicked() }
    PC.ToolTip.text: tooltip
    PC.ToolTip.visible: hover.hovered && !actionBox.childHovered && tooltip !== ""
    PC.ToolTip.delay: Kirigami.Units.toolTipDelay

    Rectangle {
        visible: row.current
        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
        width: 3
        height: 16
        radius: 2
        color: Kirigami.Theme.highlightColor
    }

    RowLayout {
        anchors { fill: parent; leftMargin: 10; rightMargin: 6 }
        spacing: 8

        Kirigami.Icon {
            source: row.icon
            fallback: "application-x-executable"
            opacity: row.faded ? 0.5 : 1
            Layout.preferredWidth: 20
            Layout.preferredHeight: 20
        }
        Mono {
            text: row.name
            font.bold: true
            opacity: row.faded ? 0.6 : 1
            Layout.fillWidth: true
            Layout.maximumWidth: implicitWidth + 1
        }
        Mono {
            text: row.note
            dim: true
            Layout.fillWidth: true
        }
        Item {
            Layout.preferredWidth: 144
            Layout.fillHeight: true
            RowLayout {
                visible: !row.reveal && row.app !== undefined
                anchors.fill: parent
                spacing: 0
                Repeater {
                    model: 3
                    Mono {
                        required property int index
                        text: !row.app ? "" : index === 0 ? row.source.formatPercent(row.app.cpu)
                            : row.source.formatShort(index === 1 ? row.app.memory : row.app.vram)
                        dim: text === "0%" || text === "–"
                        horizontalAlignment: Text.AlignRight
                        Layout.preferredWidth: 48
                    }
                }
            }
            FocusScope {
                id: actionBox
                readonly property bool childHovered: actionHover.hovered
                HoverHandler { id: actionHover }
                visible: row.reveal
                anchors.fill: parent
                RowLayout {
                    id: actionRow
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: 2
                }
            }
        }
    }
}
