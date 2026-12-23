import QtQuick
import "../Colors.js" as Colors
import qs

Rectangle {
    id: tb
    property string value
    property string placeholder: ""
    property string icon: ""
    property bool commitOnBlur: true
    property bool password: false
    property alias text: input.text
    property alias inputItem: input
    signal committed(string value)
    signal edited(string value)

    width: 240
    height: 34
    radius: Style.radiusS
    color: Colors.surfaceContainerHighest
    border.width: 1
    border.color: input.activeFocus ? Colors.primary : Colors.outlineVariant
    onValueChanged: if (!input.activeFocus) input.text = value

    Text {
        id: iconText
        visible: tb.icon !== ""
        anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
        height: parent.height
        verticalAlignment: Text.AlignVCenter
        text: tb.icon
        font.family: Style.iconFont
        width: Math.round(font.pixelSize * 1.3)
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: Style.callout
        color: Colors.onSurfaceVariant
    }

    TextInput {
        id: input
        anchors {
            left: tb.icon !== "" ? iconText.right : parent.left; leftMargin: tb.icon !== "" ? 8 : 12
            right: parent.right; rightMargin: 12
            verticalCenter: parent.verticalCenter
        }
        text: tb.value
        echoMode: tb.password ? TextInput.Password : TextInput.Normal
        font.family: Style.textFont
        font.pixelSize: Style.footnote
        color: Colors.onSurface
        selectionColor: Qt.alpha(Colors.primary, 0.4)
        clip: true
        onTextChanged: tb.edited(text)
        onAccepted: { tb.committed(text); focus = false }
        onActiveFocusChanged: if (tb.commitOnBlur && !activeFocus && text !== tb.value) tb.committed(text)
        Keys.onEscapePressed: { text = tb.value; focus = false }

        Text {
            visible: input.text === ""
            anchors.verticalCenter: parent.verticalCenter
            text: tb.placeholder
            font: input.font
            color: Colors.outline
        }
    }
}
