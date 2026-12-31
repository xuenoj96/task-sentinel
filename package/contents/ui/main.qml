import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    Plasmoid.icon: "view-grid-symbolic"
    toolTipMainText: "Task Sentinel"
    toolTipSubText: appsSource.count === 1 ? "1 window open" : appsSource.count + " windows open"

    AppsSource {
        id: appsSource
        live: root.expanded
    }

    compactRepresentation: MouseArea {
        id: compact
        property bool wasExpanded: false
        hoverEnabled: true
        Accessible.role: Accessible.Button
        Accessible.name: root.toolTipMainText + ", " + root.toolTipSubText
        onPressed: wasExpanded = root.expanded
        onClicked: root.expanded = !wasExpanded

        Kirigami.Icon {
            id: icon
            anchors.centerIn: parent
            width: Math.min(parent.width, parent.height, Kirigami.Units.iconSizes.medium)
            height: width
            source: Plasmoid.icon
            active: compact.containsMouse
        }
        Rectangle {
            visible: appsSource.count > 0
            anchors.horizontalCenter: icon.right
            anchors.verticalCenter: icon.top
            height: badge.implicitHeight
            width: Math.max(height, badge.implicitWidth + 6)
            radius: height / 2
            color: Kirigami.Theme.highlightColor
            PC.Label {
                id: badge
                anchors.centerIn: parent
                text: appsSource.count
                color: Kirigami.Theme.highlightedTextColor
                font.pixelSize: 11
                font.bold: true
            }
        }
    }

    fullRepresentation: AppsView {
        source: appsSource
        showPercent: Plasmoid.configuration.showPercent
        onUnitToggled: Plasmoid.configuration.showPercent = !Plasmoid.configuration.showPercent
        onDismiss: root.expanded = false
    }
}
