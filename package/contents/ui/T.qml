import QtQuick
import org.kde.kirigami as Kirigami

// Monospace text used everywhere in the panel.
Text {
    property bool dim: false
    font.family: Qt.fontFamilies().includes("JetBrains Mono") ? "JetBrains Mono" : Kirigami.Theme.fixedWidthFont.family
    font.pixelSize: 12
    color: Kirigami.Theme.textColor
    opacity: dim ? 0.65 : 1
    elide: Text.ElideRight
    textFormat: Text.PlainText
    verticalAlignment: Text.AlignVCenter
}
