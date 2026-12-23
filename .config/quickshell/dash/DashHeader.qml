import Quickshell
import QtQuick
import "../Colors.js" as Colors
import qs

Item {
    id: head

    property string subtitle: ""
    property var now: new Date()
    implicitHeight: 148

    Timer { interval: 5000; running: head.visible; repeat: true; triggeredOnStart: true; onTriggered: head.now = new Date() }

    Image {
        anchors.fill: parent
        source: "file://" + Quickshell.env("HOME") + "/.cache/niri-rice/wal-matugen.png"
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        sourceSize.width: 760
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.alpha(Colors.surfaceContainer, 0.15) }
            GradientStop { position: 0.45; color: Qt.alpha(Colors.surfaceContainer, 0.75) }
            GradientStop { position: 1.0; color: Qt.alpha(Colors.surfaceContainer, 0.98) }
        }
    }

    Column {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 22; rightMargin: 22; bottomMargin: 14 }
        spacing: 2

        Text {
            text: Qt.formatTime(head.now, "HH:mm")
            font.family: Style.textFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: 52
            font.weight: Font.DemiBold
            color: Colors.onSurface
        }
        Text {
            text: Qt.formatDate(head.now, "dddd d. MMMM")
            font.family: Style.textFont
            font.pixelSize: Style.body
            color: Colors.onSurface
        }
        Text {
            visible: head.subtitle !== ""
            text: head.subtitle
            font.family: Style.textFont
            font.pixelSize: Style.caption
            color: Colors.onSurfaceVariant
        }
    }
}
