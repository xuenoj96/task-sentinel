import QtQuick
import org.kde.plasma.components as PC
import org.kde.kirigami as Kirigami

PC.Label {
    property bool dim: false
    textFormat: Text.PlainText
    font.family: Kirigami.Theme.fixedWidthFont.family
    font.pointSize: Math.max(8, Kirigami.Theme.defaultFont.pointSize * 0.92)
    opacity: dim ? 0.6 : 1
    elide: Text.ElideRight
}
