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
    readonly property bool hovered: hover.hovered
    readonly property bool reveal: hovered || activeFocus || actionBox.activeFocus || holdActions
    default property alias actions: actionRow.data
    signal clicked()

    implicitHeight: 30
    radius: 2
    color: current ? Qt.alpha(Kirigami.Theme.highlightColor, 0.18)
                   : Qt.alpha(Kirigami.Theme.textColor, reveal ? 0.12 : 0)
    border.width: activeFocus ? 1 : 0
    border.color: Kirigami.Theme.highlightColor

    activeFocusOnTab: true
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Keys.onSpacePressed: clicked()
    Accessible.role: Accessible.Button
    Accessible.name: [name, note, tooltip].filter(t => t).join(", ")
    Accessible.onPressAction: clicked()

    HoverHandler { id: hover }
    // A MouseArea, not a TapHandler: the buttons above it must keep their clicks to themselves.
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: row.clicked() }

    PC.ToolTip.text: tooltip
    PC.ToolTip.visible: hovered && tooltip !== ""
    PC.ToolTip.delay: 1000

    RowLayout {
        anchors { fill: parent; leftMargin: 8; rightMargin: 4 }
        spacing: 8

        Kirigami.Icon {
            source: row.icon
            fallback: "application-x-executable"
            opacity: row.faded ? 0.5 : 1
            Layout.preferredWidth: 18
            Layout.preferredHeight: 18
        }
        T {
            text: row.name
            font.bold: true
            opacity: row.faded ? 0.6 : 1
            Layout.fillWidth: true
            Layout.maximumWidth: implicitWidth + 1
        }
        T {
            text: row.note
            color: Kirigami.Theme.neutralTextColor
            Layout.fillWidth: true
        }
        Item {
            Layout.preferredWidth: 156
            Layout.fillHeight: true
            RowLayout {
                visible: !row.reveal && row.app !== undefined
                anchors { fill: parent; rightMargin: 4 }
                spacing: 0
                Repeater {
                    model: 3
                    T {
                        required property int index
                        text: !row.app ? "" : index === 0 ? row.source.formatPercent(row.app.cpu)
                            : row.source.formatShort(index === 1 ? row.app.memory : row.app.vram)
                        dim: text === "0%" || text === "–"
                        horizontalAlignment: Text.AlignRight
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                    }
                }
            }
            FocusScope {
                id: actionBox
                visible: row.reveal
                anchors.fill: parent
                RowLayout {
                    id: actionRow
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: 0
                }
            }
        }
    }
}
