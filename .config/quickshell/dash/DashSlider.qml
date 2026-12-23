import QtQuick
import "../Colors.js" as Colors
import qs

Item {
    id: s
    property string icon: ""
    property int value: 0
    property bool dimmed: false
    property bool scrolling: false
    property string name: ""
    signal moved(int v)
    signal released(int v)
    signal iconClicked()

    implicitHeight: 44
    activeFocusOnTab: true
    Accessible.role: Accessible.Slider
    Accessible.name: name + " " + value + " %"
    function step(d) { released(Math.max(0, Math.min(100, value + d))) }
    Keys.onLeftPressed: step(-5)
    Keys.onRightPressed: step(5)
    Keys.onSpacePressed: e => { if (!e.isAutoRepeat) { iconClicked() } }
    readonly property bool dragging: drag.pressed
    property int dragValue: 0
    readonly property int shown: dragging ? dragValue : value
    readonly property real fillWidth: height + (width - height) * Math.max(0, Math.min(100, shown)) / 100

    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        color: Colors.surfaceContainerHigh
        clip: true

        Rectangle {
            id: fill
            height: parent.height
            width: s.fillWidth
            radius: height / 2
            color: s.dimmed ? Colors.outline : Colors.primary
            Behavior on width { enabled: !s.dragging; NumberAnimation { duration: Style.fast; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: Style.fast } }
        }
    }

    MouseArea {
        id: drag
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        function pick(x) { return Math.round(Math.max(0, Math.min(1, (x - s.height / 2) / (width - s.height))) * 100) }
        onPressed: e => { s.dragValue = pick(e.x); throttle.restart() }
        onPositionChanged: e => { s.dragValue = pick(e.x); if (!throttle.running) throttle.restart() }
        onReleased: { throttle.stop(); s.released(s.dragValue) }
        onWheel: w => {
            if (s.scrolling) w.accepted = false
            else s.step(w.angleDelta.y > 0 ? 5 : -5)
        }
    }
    Timer { id: throttle; interval: 60; onTriggered: s.moved(s.dragValue) }

    Text {
        id: ic
        x: 0; width: s.height; height: s.height
        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
        text: s.icon
        font.family: Style.iconFont
        font.pixelSize: 18
        color: s.dimmed ? Colors.surface : Colors.onPrimary
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: s.iconClicked() }
    }
    Text {
        id: num
        x: s.width - width - 16
        anchors.verticalCenter: parent.verticalCenter
        text: s.shown
        font.family: Style.textFont
        font.pixelSize: Style.footnote
        color: Colors.onSurfaceVariant
    }
    Item {
        width: fill.width; height: parent.height
        clip: true
        Text {
            x: num.x; y: num.y
            text: num.text
            font: num.font
            color: s.dimmed ? Colors.surface : Colors.onPrimary
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: "transparent"
        border.width: s.activeFocus ? 2 : 0
        border.color: Colors.onSurface
    }
}
