import Quickshell
import QtQuick
import "Colors.js" as Colors
import qs

Item {
    id: root

    implicitWidth: 340
    implicitHeight: 52

    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/"
    property string armed: ""
    property real armedAt: 0
    signal opened()

    readonly property var actions: [
        { id: "lock",   icon: "\u{f033e}", label: "Lock",      confirm: false, cmd: [bin + "rp-lock"] },
        { id: "reboot", icon: "\u{f0709}", label: "Restart",   confirm: true,  cmd: ["systemctl", "reboot"] },
        { id: "power",  icon: "\u{f0425}", label: "Shut down", confirm: true,  cmd: ["systemctl", "poweroff"] },
        { id: "settings", icon: "\u{f0493}", label: "Settings", confirm: false, cmd: [bin + "rp-shell", "settings", "open"] },
    ]

    function press(a) {
        if (!a.confirm) { if (a.id === "settings") opened(); Quickshell.execDetached(a.cmd); return }
        if (armed !== a.id) {
            armed = a.id
            armedAt = Date.now()
            disarm.restart()
            return
        }
        if (Date.now() - armedAt < 150) return
        armed = ""
        Quickshell.execDetached(a.cmd)
    }

    Timer { id: disarm; interval: 4000; onTriggered: root.armed = "" }

    Row {
        anchors.fill: parent
        spacing: 8

        Repeater {
            model: root.actions

            Rectangle {
                id: btn
                required property var modelData
                readonly property bool isArmed: root.armed === modelData.id

                width: (root.width - 24) / 4
                height: root.height
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: isArmed ? "Confirm " + modelData.label : modelData.label
                Accessible.onPressAction: root.press(btn.modelData)
                Keys.onSpacePressed: e => { if (!e.isAutoRepeat) { root.press(btn.modelData) } }
                Keys.onReturnPressed: e => { if (!e.isAutoRepeat) { root.press(btn.modelData) } }
                Keys.onEnterPressed: e => { if (!e.isAutoRepeat) { root.press(btn.modelData) } }
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: "transparent"
                    border.width: btn.activeFocus ? 2 : 0
                    border.color: Colors.onSurface
                }
                radius: Style.radiusM
                color: isArmed ? Qt.alpha(Colors.errorColor, hover.containsMouse ? 0.32 : 0.24)
                     : hover.containsMouse ? Colors.surfaceContainerHighest : Colors.surfaceContainerHigh
                border.width: isArmed ? 1 : 0
                border.color: Colors.errorColor
                Behavior on color { ColorAnimation { duration: Style.fast } }

                Column {
                    anchors.centerIn: parent
                    spacing: 3

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: btn.isArmed ? "\u{f012c}" : btn.modelData.icon
                        font.pixelSize: 17
                        font.family: Style.iconFont
                        width: Math.round(font.pixelSize * 1.3)
                        horizontalAlignment: Text.AlignHCenter
                        color: btn.isArmed ? Colors.errorColor : Colors.onSurface
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: btn.isArmed ? "Confirm" : btn.modelData.label
                        font.pixelSize: Style.caption
                        font.weight: btn.isArmed ? Font.DemiBold : Font.Normal
                        font.family: Style.textFont
                        color: btn.isArmed ? Colors.errorColor : Colors.onSurfaceVariant
                    }
                }

                MouseArea {
                    id: hover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.press(btn.modelData)
                }
            }
        }
    }
}
