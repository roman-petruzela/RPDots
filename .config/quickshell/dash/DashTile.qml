import QtQuick
import "../Colors.js" as Colors
import qs

Rectangle {
    id: tile
    property string icon: ""
    property string label: ""
    property bool active: false
    property bool busy: false
    signal clicked()
    signal rightClicked()
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.onPressAction: if (!busy) clicked()
    Keys.onSpacePressed: e => { if (!e.isAutoRepeat) { if (!busy) clicked() } }
    Keys.onReturnPressed: e => { if (!e.isAutoRepeat) { if (!busy) clicked() } }
    Keys.onEnterPressed: e => { if (!e.isAutoRepeat) { if (!busy) clicked() } }
    Accessible.checked: active
    Keys.onMenuPressed: e => { if (!e.isAutoRepeat) { if (!busy) rightClicked() } }
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: "transparent"
        border.width: tile.activeFocus ? 2 : 0
        border.color: Colors.onSurface
    }

    implicitHeight: 64
    radius: Style.radiusM
    color: active ? Colors.primaryContainer
         : hover.containsMouse ? Colors.surfaceContainerHighest : Colors.surfaceContainerHigh
    Behavior on color { ColorAnimation { duration: Style.fast } }

    readonly property color fg: active ? Colors.onPrimaryContainer : Colors.onSurfaceVariant

    Column {
        anchors.centerIn: parent
        spacing: 4
        opacity: tile.busy ? 0.5 : 1
        Behavior on opacity { NumberAnimation { duration: Style.fast } }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: tile.icon
            font.family: Style.iconFont
            font.pixelSize: 20
            color: tile.active ? Colors.onPrimaryContainer : Colors.onSurface
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            width: tile.width - 4
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: tile.label
            font.family: Style.font
            font.pixelSize: Style.caption
            color: tile.fg
        }
    }

    MouseArea {
        id: hover
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: e => {
            if (tile.busy) return
            if (e.button === Qt.RightButton) tile.rightClicked()
            else tile.clicked()
        }
    }
}
