import QtQuick
import ".."
import "../Colors.js" as Colors
import qs

BarPopup {
    id: pop
    property bool targetHovered: false
    readonly property bool anyHovered: targetHovered || hovered
    padding: 12
    grabFocus: true

    function toggle() {
        if (open) { dismiss(); return }
        cal.reset()
        show()
        if (!anyHovered) closeDelay.restart()
    }

    Timer { id: closeDelay; interval: 1200; onTriggered: if (!pop.anyHovered) pop.dismiss() }
    onAnyHoveredChanged: if (anyHovered) closeDelay.stop(); else if (open) closeDelay.restart()

    property var now: new Date()
    Timer { interval: 1000; running: pop.visible; repeat: true; triggeredOnStart: true; onTriggered: pop.now = new Date() }

    Column {
        width: cal.width
        spacing: 10

        Rectangle {
            width: parent.width
            height: head.height + 24
            radius: Style.radiusM
            color: Colors.primaryContainer

            Column {
                id: head
                anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }

                Row {
                    spacing: 6
                    Text {
                        id: hm
                        text: Qt.formatTime(pop.now, "HH:mm")
                        font.family: Style.textFont
                        font.pixelSize: 36
                        font.weight: Font.Bold
                        font.features: { "tnum": 1 }
                        color: Colors.onPrimaryContainer
                    }
                    Text {
                        anchors.baseline: hm.baseline
                        text: Qt.formatTime(pop.now, "ss")
                        font.family: Style.textFont
                        font.pixelSize: 16
                        font.features: { "tnum": 1 }
                        color: Qt.alpha(Colors.onPrimaryContainer, 0.7)
                    }
                }
                Text {
                    text: pop.now.toLocaleDateString(Qt.locale("en_US"), "dddd, d MMMM")
                    font.family: Style.textFont
                    font.pixelSize: Style.body
                    color: Colors.onPrimaryContainer
                }
            }
        }

        CalendarWidget { id: cal }
    }
}
