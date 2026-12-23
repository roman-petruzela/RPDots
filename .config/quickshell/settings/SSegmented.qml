import QtQuick
import "../Colors.js" as Colors
import qs

Rectangle {
    id: seg
    property var options: []
    property var labels: []
    property string current
    signal picked(string value)

    width: segRow.width + 6
    height: 32
    radius: Style.radiusS
    color: Colors.surfaceContainerHighest

    Row {
        id: segRow
        x: 3; y: 3
        spacing: 2
        Repeater {
            model: seg.options
            Rectangle {
                required property var modelData
                required property int index
                readonly property bool sel: String(modelData) === seg.current
                width: Math.max(56, segText.implicitWidth + 22)
                height: 26
                activeFocusOnTab: true
                Accessible.role: Accessible.RadioButton
                Accessible.name: segText.text
                Accessible.onPressAction: seg.picked(String(modelData))
                Keys.onSpacePressed: e => { if (!e.isAutoRepeat) { seg.picked(String(modelData)) } }
                Keys.onReturnPressed: e => { if (!e.isAutoRepeat) { seg.picked(String(modelData)) } }
                Keys.onEnterPressed: e => { if (!e.isAutoRepeat) { seg.picked(String(modelData)) } }
                id: opt
                Accessible.checked: sel
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: "transparent"
                    border.width: opt.activeFocus ? 2 : 0
                    border.color: Colors.onSurface
                }
                radius: Style.radiusS
                color: sel ? Colors.primary : segHover.hovered ? Qt.alpha(Colors.onSurface, 0.06) : "transparent"
                Behavior on color { ColorAnimation { duration: Style.fast } }
                HoverHandler { id: segHover }
                Text {
                    id: segText
                    anchors.centerIn: parent
                    text: seg.labels[index] ?? String(modelData)
                    font.family: Style.textFont
                    font.pixelSize: Style.footnote
                    color: sel ? Colors.onPrimary : Colors.onSurfaceVariant
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: seg.picked(String(modelData))
                }
            }
        }
    }
}
