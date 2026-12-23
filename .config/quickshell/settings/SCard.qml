import QtQuick
import "../Colors.js" as Colors
import qs

Rectangle {
    radius: Style.radiusM
    color: Qt.alpha(Colors.surfaceContainerHigh, 0.55)
    border.width: 1
    border.color: Qt.alpha(Colors.outlineVariant, 0.5)
}
