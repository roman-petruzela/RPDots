import QtQuick
import "../Colors.js" as Colors
import qs

Rectangle {
    id: tile
    property string icon: ""
    property string label: ""
    property bool active: false
    property bool busy: false
    property bool wide: false
    property string detail: ""
    signal clicked()
    signal rightClicked()
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: detail !== "" ? label + ", " + detail : label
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

    implicitHeight: wide ? 56 : 58
    radius: wide ? Style.radiusL : Style.radiusM
    color: active ? Colors.primaryContainer
         : hover.containsMouse ? Colors.surfaceContainerHighest : Colors.surfaceContainerHigh
    Behavior on color { ColorAnimation { duration: Style.fast } }

    readonly property color fg: active ? Colors.onPrimaryContainer : Colors.onSurfaceVariant

    Column {
        visible: !tile.wide
        anchors.centerIn: parent
        spacing: 4
        opacity: tile.busy ? 0.5 : 1
        Behavior on opacity { NumberAnimation { duration: Style.fast } }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: tile.icon
            font.family: Style.iconFont
            width: Math.round(font.pixelSize * 1.3)
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: 18
            color: tile.active ? Colors.onPrimaryContainer : Colors.onSurface
        }
        Text {
            width: tile.width - 4
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: tile.label
            font.family: Style.textFont
            font.pixelSize: Style.caption
            color: tile.fg
        }
    }

    Row {
        visible: tile.wide
        anchors { fill: parent; leftMargin: 14; rightMargin: 10 }
        spacing: 12
        opacity: tile.busy ? 0.5 : 1
        Behavior on opacity { NumberAnimation { duration: Style.fast } }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: 22
            text: tile.icon
            font.family: Style.iconFont
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: 20
            color: tile.active ? Colors.onPrimaryContainer : Colors.onSurface
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 34
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: tile.label
                font.family: Style.textFont
                font.pixelSize: Style.body
                font.weight: Font.DemiBold
                color: tile.active ? Colors.onPrimaryContainer : Colors.onSurface
            }
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: tile.detail
                font.family: Style.textFont
                font.pixelSize: Style.caption
                color: tile.fg
            }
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
