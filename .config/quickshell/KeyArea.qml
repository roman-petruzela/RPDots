import QtQuick
import "Colors.js" as Colors

Item {
    id: area
    property string name
    property bool checked: false
    signal activated()

    anchors.fill: parent
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: name
    Accessible.checked: checked
    Accessible.onPressAction: activated()
    function press(e) { if (!e.isAutoRepeat) activated() }
    Keys.onSpacePressed: e => press(e)
    Keys.onReturnPressed: e => press(e)
    Keys.onEnterPressed: e => press(e)

    Rectangle {
        anchors.fill: parent
        radius: area.parent.radius ?? 6
        color: "transparent"
        border.width: area.activeFocus ? 2 : 0
        border.color: Colors.onSurface
    }
}
