import Quickshell.Widgets
import Quickshell.Services.SystemTray
import QtQuick
import QtQuick.Effects
import "../Colors.js" as Colors
import qs

BarPopup {
    id: pop
    required property var hidden
    required property var trayMenu
    readonly property string fontFamily: Style.font
    padding: 8
    alignRight: true
    grabFocus: true

    function toggle() { if (visible && open) dismiss(); else show() }
    onOpenChanged: if (!open) trayMenu.dismiss()
    onVisibleChanged: if (!visible) trayMenu.visible = false

    Grid {
        columns: 5
        spacing: 4

        Repeater {
            model: SystemTray.items
            Rectangle {
                id: ti
                required property SystemTrayItem modelData
                readonly property bool symbolic: (modelData.icon || "").indexOf("symbolic") >= 0
                readonly property string title: modelData.tooltipTitle || modelData.title || modelData.id
                visible: !pop.hidden.includes(modelData.id)
                width: 32; height: 32
                radius: Style.radiusS
                color: area.containsMouse ? Qt.alpha(Colors.primary, 0.18) : "transparent"
                Behavior on color { ColorAnimation { duration: Style.fast } }

                Item {
                    anchors.centerIn: parent
                    width: 20; height: 20
                    IconImage {
                        id: trayIcon
                        anchors.fill: parent
                        visible: !ti.symbolic
                        source: {
                            const ic = ti.modelData.icon
                            if (!ic) return ""
                            return ic.startsWith("/") ? "file://" + ic : ic
                        }
                    }
                    MultiEffect {
                        visible: ti.symbolic
                        anchors.fill: parent
                        source: trayIcon
                        brightness: 1.0
                        colorization: 1.0
                        colorizationColor: Colors.onSurface
                    }
                    Rectangle {
                        visible: trayIcon.status !== Image.Ready
                        anchors.fill: parent
                        radius: 5
                        color: Qt.alpha(Colors.primary, 0.18)
                        Text {
                            anchors.centerIn: parent
                            text: ti.title.charAt(0).toUpperCase()
                            font.family: pop.fontFamily
                            font.pixelSize: Style.caption
                            font.weight: Font.Bold
                            color: Colors.primary
                        }
                    }
                }
                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: e => {
                        if (e.button === Qt.LeftButton && !ti.modelData.onlyMenu) { pop.dismiss(); ti.modelData.activate() }
                        else if (e.button === Qt.MiddleButton) { pop.dismiss(); ti.modelData.secondaryActivate() }
                        else if (ti.modelData.hasMenu) pop.trayMenu.toggleAt(ti, ti.modelData.menu, ti.title)
                    }
                    onWheel: e => ti.modelData.scroll(e.angleDelta.y, false)
                }
                BarTooltip { target: ti; text: ti.title; wanted: area.containsMouse && !(pop.trayMenu.visible && pop.trayMenu.owner === ti) }
            }
        }
    }
}
