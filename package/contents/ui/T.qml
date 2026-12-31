import QtQuick
import org.kde.kirigami as Kirigami
import "mono.js" as Mono

// Monospace text used everywhere in the panel.
Text {
    property bool dim: false
    font.family: Mono.family(Kirigami.Theme.fixedWidthFont.family)
    font.pixelSize: 12
    color: Kirigami.Theme.textColor
    opacity: dim ? 0.65 : 1
    elide: Text.ElideRight
    textFormat: Text.PlainText
    verticalAlignment: Text.AlignVCenter
}
