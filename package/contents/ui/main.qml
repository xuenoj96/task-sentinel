import QtQuick
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    Plasmoid.icon: "view-visible-symbolic"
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
            width: Math.min(parent.width, parent.height, Kirigami.Units.iconSizes.smallMedium)
            height: width
            source: Qt.resolvedUrl("../icons/sentinel.svg")
            isMask: true
            color: compact.containsMouse ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
        }
    }

    fullRepresentation: AppsView {
        source: appsSource
        onDismiss: root.expanded = false
    }
}
