import Quickshell
import QtQuick
import ".."
import "../Colors.js" as Colors
import qs

BarPopup {
    id: pop
    required property var devices
    property bool targetHovered: false
    readonly property bool anyHovered: targetHovered || hovered
    padding: 10
    alignRight: true
    grabFocus: true

    function toggle() {
        if (open) { dismiss(); return }
        devices.error = ""
        devices.refresh()
        show()
        if (!anyHovered) closeDelay.restart()
    }

    Timer { id: closeDelay; interval: 1500; onTriggered: if (!pop.anyHovered && !pop.devices.busy) pop.dismiss() }
    onAnyHoveredChanged: if (anyHovered) closeDelay.stop(); else if (open) closeDelay.restart()
    Connections {
        target: pop.devices
        function onDrivesChanged() { if (pop.devices.drives.length === 0) pop.dismiss() }
    }

    function human(b) {
        const u = ["B", "KB", "MB", "GB", "TB"]
        let i = 0
        while (b >= 1000 && i < u.length - 1) { b /= 1000; i++ }
        return b.toFixed(i < 3 ? 0 : 1) + " " + u[i]
    }

    component IconBtn: Rectangle {
        id: ib
        property string icon
        property string tip
        property bool danger: false
        signal clicked()
        width: 26; height: 26; radius: 8
        color: ibHover.hovered ? Qt.alpha(danger ? Colors.errorColor : Colors.primary, 0.18) : "transparent"
        Behavior on color { ColorAnimation { duration: Style.fast } }
        opacity: pop.devices.busy ? 0.5 : 1
        Text {
            anchors.centerIn: parent
            text: ib.icon
            font.family: Style.iconFont
            width: Math.round(font.pixelSize * 1.3)
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: Style.callout
            color: ib.danger ? Colors.errorColor : Colors.onSurfaceVariant
        }
        HoverHandler { id: ibHover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: if (!pop.devices.busy) ib.clicked() }
    }

    Column {
        width: 300
        spacing: 4

        Repeater {
            model: pop.devices.drives
            Column {
                id: drive
                required property var modelData
                width: parent.width
                spacing: 2

                Item {
                    width: parent.width
                    height: 30
                    Text {
                        id: dIcon
                        anchors { left: parent.left; leftMargin: 6; verticalCenter: parent.verticalCenter }
                        text: drive.modelData.bus === "usb" ? "\u{f129e}" : "\u{f02ca}"
                        font.family: Style.iconFont
                        width: Math.round(font.pixelSize * 1.3)
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: 15
                        color: Colors.primary
                    }
                    Column {
                        anchors { left: dIcon.right; leftMargin: 10; right: ejectBtn.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                        Text {
                            width: parent.width
                            text: drive.modelData.name
                            elide: Text.ElideRight
                            font.family: Style.textFont
                            font.pixelSize: Style.footnote
                            font.weight: Font.Medium
                            color: Colors.onSurface
                        }
                        Text {
                            text: pop.human(drive.modelData.size) + (drive.modelData.bus ? " · " + drive.modelData.bus.toUpperCase() : "")
                            font.family: Style.textFont
                            font.pixelSize: Style.caption
                            color: Colors.onSurfaceVariant
                        }
                    }
                    IconBtn {
                        id: ejectBtn
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        icon: "\u{f01ea}"
                        onClicked: pop.devices.run(["eject", drive.modelData.disk])
                    }
                }

                Repeater {
                    model: drive.modelData.parts
                    Rectangle {
                        id: part
                        required property var modelData
                        readonly property bool mounted: modelData.mount !== ""
                        width: drive.width
                        height: 30
                        radius: Style.radiusS
                        color: partHover.hovered ? Colors.surfaceContainerHighest : "transparent"
                        Behavior on color { ColorAnimation { duration: Style.fast } }
                        HoverHandler { id: partHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            onTapped: {
                                Quickshell.execDetached([pop.devices.bin, "open", part.modelData.dev])
                                pop.dismiss()
                            }
                        }
                        Text {
                            id: pDot
                            anchors { left: parent.left; leftMargin: 32; verticalCenter: parent.verticalCenter }
                            text: part.mounted ? "\u{f0770}" : "\u{f0256}"
                            font.family: Style.iconFont
                            width: Math.round(font.pixelSize * 1.3)
                            horizontalAlignment: Text.AlignHCenter
                            font.pixelSize: Style.body
                            color: part.mounted ? Colors.tertiary : Colors.onSurfaceVariant
                        }
                        Text {
                            anchors { left: pDot.right; leftMargin: 8; right: mBtn.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                            text: part.modelData.label + "  <font color=\"" + Colors.onSurfaceVariant + "\">"
                                + part.modelData.fs + " · " + pop.human(part.modelData.size) + "</font>"
                            textFormat: Text.StyledText
                            elide: Text.ElideRight
                            font.family: Style.textFont
                            font.pixelSize: Style.caption
                            color: partHover.hovered ? Colors.primary : Colors.onSurface
                        }
                        IconBtn {
                            id: mBtn
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            icon: part.mounted ? "\u{f033a}" : "\u{f0339}"
                            onClicked: pop.devices.run([part.mounted ? "unmount" : "mount", part.modelData.dev])
                        }
                    }
                }
            }
        }

        Text {
            visible: pop.devices.error !== ""
            width: parent.width
            leftPadding: 6
            wrapMode: Text.Wrap
            text: pop.devices.error
            font.family: Style.textFont
            font.pixelSize: Style.caption
            color: Colors.errorColor
        }

        Rectangle { width: parent.width; height: 1; color: Qt.alpha(Colors.outlineVariant, 0.6) }

        Rectangle {
            width: parent.width
            height: 28
            radius: Style.radiusS
            color: setHover.hovered ? Colors.surfaceContainerHighest : "transparent"
            HoverHandler { id: setHover; cursorShape: Qt.PointingHandCursor }
            TapHandler {
                onTapped: {
                    Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rp-shell", "settings", "devices"])
                    pop.dismiss()
                }
            }
            Text {
                anchors { left: parent.left; leftMargin: 6; verticalCenter: parent.verticalCenter }
                text: "\u{f0493}  Devices…"
                font.family: Style.textFont
                font.pixelSize: Style.caption
                color: setHover.hovered ? Colors.primary : Colors.onSurfaceVariant
            }
        }
    }
}
