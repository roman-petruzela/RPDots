import QtQuick
import "Colors.js" as Colors
import qs

Rectangle {
    id: card

    property bool shown: true
    readonly property int openDuration: Style.normal
    readonly property int closeDuration: Style.fast

    radius: Style.radiusL
    color: Style.glass(Colors.surfaceContainer, 0.94)
    border.width: 1
    border.color: Colors.outlineVariant

    opacity: shown ? 1 : 0
    transform: Translate {
        y: card.shown ? 0 : -20
        Behavior on y { NumberAnimation { duration: card.shown ? card.openDuration : card.closeDuration; easing.type: Easing.OutCubic } }
    }
    Behavior on opacity { NumberAnimation { duration: card.shown ? Style.fast : card.closeDuration } }
}
