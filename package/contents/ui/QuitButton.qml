import QtQuick
import org.kde.plasma.components as PC
import org.kde.kirigami as Kirigami

// Quit, confirm, wait, and offer to force it only if the app stays.
PC.ToolButton {
    id: button

    required property AppsSource source
    required property string key
    property bool confirming: false
    readonly property var state_: source.stopping[key]
    readonly property bool waiting: state_ !== undefined && !state_.stuck

    enabled: !waiting
    text: waiting ? "Quitting…" : state_ ? "Force quit" : confirming ? "Really quit?" : "Quit"
    icon.name: state_ && state_.stuck ? "dialog-warning-symbolic" : ""
    onKeyChanged: confirming = false
    onClicked: {
        if (state_) {
            source.stopApp(key, true);
        } else if (confirming) {
            confirming = false;
            source.stopApp(key, false);
        } else {
            confirming = true;
        }
    }

    Timer { running: button.confirming; interval: 4000; onTriggered: button.confirming = false }

    PC.ToolTip.text: state_ ? "It has not quit yet and may be asking you to save. Forcing it loses unsaved work."
                            : "Quits the whole app, not just its window"
    PC.ToolTip.visible: hovered
    PC.ToolTip.delay: Kirigami.Units.toolTipDelay
}
