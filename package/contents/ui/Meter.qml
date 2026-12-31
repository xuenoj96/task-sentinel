import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PC
import org.kde.kirigami as Kirigami

// One line: name, segmented bar, value.
RowLayout {
    id: meter

    property string title
    property string value
    property string hint
    property real percent: 0
    property bool clickable: false
    readonly property int segments: 14
    readonly property color level: percent >= 90 ? Kirigami.Theme.negativeTextColor
        : percent >= 75 ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.highlightColor
    signal clicked()

    spacing: 8
    activeFocusOnTab: clickable
    Keys.onReturnPressed: if (clickable) clicked()
    Keys.onSpacePressed: if (clickable) clicked()
    Accessible.role: clickable ? Accessible.Button : Accessible.StaticText
    Accessible.name: title + " " + value + ". " + hint
    Accessible.onPressAction: if (clickable) clicked()

    Mono {
        text: meter.title
        dim: !meter.activeFocus
        Layout.preferredWidth: 32
    }
    Row {
        id: bar
        spacing: 2
        Layout.fillWidth: true
        Layout.preferredHeight: 10
        Repeater {
            model: meter.segments
            Rectangle {
                required property int index
                width: (bar.width - (meter.segments - 1) * bar.spacing) / meter.segments
                height: 10
                radius: 2
                color: index < Math.ceil(meter.percent / 100 * meter.segments - 0.05)
                    ? meter.level : Qt.alpha(Kirigami.Theme.textColor, 0.12)
            }
        }
    }
    Mono {
        text: meter.value
        font.bold: true
        horizontalAlignment: Text.AlignRight
        Layout.preferredWidth: 42
    }

    HoverHandler { id: hover; cursorShape: meter.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor }
    TapHandler { enabled: meter.clickable; onTapped: meter.clicked() }
    PC.ToolTip.text: hint
    PC.ToolTip.visible: hover.hovered && hint !== ""
    PC.ToolTip.delay: Kirigami.Units.toolTipDelay
}
