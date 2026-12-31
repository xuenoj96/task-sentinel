import org.kde.plasma.components as PC
import org.kde.kirigami as Kirigami

PC.ToolButton {
    implicitWidth: 26
    implicitHeight: 26
    display: PC.AbstractButton.IconOnly
    PC.ToolTip.text: text
    PC.ToolTip.visible: hovered
    PC.ToolTip.delay: Kirigami.Units.toolTipDelay
}
