import QtQuick
import "../Colors.js" as Colors
import qs

Rectangle {
    id: tg
    property bool checked
    property string label: parent?.parent?.label ?? ""
    signal toggled(bool value)
    activeFocusOnTab: true
    Accessible.role: Accessible.CheckBox
    Accessible.name: label || "Toggle"
    Accessible.onPressAction: toggled(!checked)
    Keys.onSpacePressed: e => { if (!e.isAutoRepeat) { toggled(!checked) } }
    Keys.onReturnPressed: e => { if (!e.isAutoRepeat) { toggled(!checked) } }
    Keys.onEnterPressed: e => { if (!e.isAutoRepeat) { toggled(!checked) } }
    Accessible.checked: checked
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: "transparent"
        border.width: tg.activeFocus ? 2 : 0
        border.color: Colors.onSurface
    }

    width: 46; height: 26; radius: 13
    color: checked ? Colors.primary : Colors.surfaceContainerHighest
    border.width: 1
    border.color: checked ? Colors.primary : Colors.outlineVariant
    Behavior on color { ColorAnimation { duration: Style.fast } }

    Rectangle {
        width: 20; height: 20; radius: 10
        anchors.verticalCenter: parent.verticalCenter
        x: tg.checked ? tg.width - width - 3 : 3
        color: tg.checked ? Colors.onPrimary : Colors.outline
        Behavior on x { NumberAnimation { duration: Style.fast; easing.type: Easing.OutCubic } }
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: tg.toggled(!tg.checked)
    }
}
