import QtQuick
import "../Colors.js" as Colors
import qs

Rectangle {
    id: btn
    property string text
    property string icon: ""
    property bool busy: false
    property bool danger: false
    property bool flat: false
    signal clicked()
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: text !== "" ? text : icon
    Accessible.onPressAction: if (!busy) clicked()
    Keys.onSpacePressed: e => { if (!e.isAutoRepeat) { if (!busy) clicked() } }
    Keys.onReturnPressed: e => { if (!e.isAutoRepeat) { if (!busy) clicked() } }
    Keys.onEnterPressed: e => { if (!e.isAutoRepeat) { if (!busy) clicked() } }
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: "transparent"
        border.width: btn.activeFocus ? 2 : 0
        border.color: Colors.onSurface
    }

    readonly property color accent: danger ? Colors.errorColor : Colors.primary

    width: text === "" && icon !== "" ? height : btnRow.width + 28
    height: 34
    radius: Style.radiusS
    color: flat && !btnHover.hovered ? "transparent"
        : Qt.alpha(accent, btnHover.hovered ? 0.22 : 0.12)
    border.width: flat ? 0 : 1
    border.color: Qt.alpha(accent, 0.45)
    opacity: busy ? 0.55 : 1
    Behavior on color { ColorAnimation { duration: Style.fast } }
    HoverHandler { id: btnHover }

    Row {
        id: btnRow
        anchors.centerIn: parent
        height: parent.height
        spacing: 8
        Text {
            visible: btn.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            height: parent.height
            verticalAlignment: Text.AlignVCenter
            text: btn.icon
            font.family: Style.font
            font.pixelSize: 14
            color: btn.accent
        }
        Text {
            visible: btn.text !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: btn.text
            font.family: Style.font
            font.pixelSize: 12
            color: Colors.onSurface
        }
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: btn.busy ? Qt.BusyCursor : Qt.PointingHandCursor
        onClicked: if (!btn.busy) btn.clicked()
    }
}
