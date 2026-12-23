import QtQuick
import "../Colors.js" as Colors
import qs

Rectangle {
    id: chip
    property string text
    property int count: -1
    property bool selected: false
    signal clicked()
    activeFocusOnTab: true
    Accessible.role: Accessible.CheckBox
    Accessible.name: text
    Accessible.onPressAction: clicked()
    Keys.onSpacePressed: e => { if (!e.isAutoRepeat) { clicked() } }
    Keys.onReturnPressed: e => { if (!e.isAutoRepeat) { clicked() } }
    Keys.onEnterPressed: e => { if (!e.isAutoRepeat) { clicked() } }
    Accessible.checked: selected
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: "transparent"
        border.width: chip.activeFocus ? 2 : 0
        border.color: Colors.onSurface
    }

    width: chipRow.width + 24
    height: 30
    radius: 15
    color: selected ? Qt.alpha(Colors.primary, 0.22)
        : chipHover.hovered ? Qt.alpha(Colors.onSurface, 0.06) : "transparent"
    border.width: 1
    border.color: selected ? Qt.alpha(Colors.primary, 0.6) : Colors.outlineVariant
    Behavior on color { ColorAnimation { duration: Style.fast } }
    HoverHandler { id: chipHover }

    Row {
        id: chipRow
        anchors.centerIn: parent
        height: parent.height
        spacing: 6
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: chip.text
            font.family: Style.textFont
            font.pixelSize: Style.footnote
            color: chip.selected ? Colors.onSurface : Colors.onSurfaceVariant
        }
        Text {
            visible: chip.count >= 0
            anchors.verticalCenter: parent.verticalCenter
            text: chip.count
            font.family: Style.textFont
            font.pixelSize: Style.caption
            color: chip.selected ? Colors.primary : Colors.outline
        }
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: chip.clicked()
    }
}
