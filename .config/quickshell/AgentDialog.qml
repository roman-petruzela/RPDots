import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "Colors.js" as Colors
import "settings"
import qs

PanelWindow {
    id: root

    property var queue: []
    readonly property var current: queue[0] ?? null
    property var values: ({})

    visible: false
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rp-overlay"
    WlrLayershell.keyboardFocus: pop.shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    PopAnim { id: pop; window: root; target: card }
    FocusedOutput { id: opener; window: root }

    onCurrentChanged: {
        values = {}
        if (current && current.fields.length === 0) card.forceActiveFocus()
        if (!current) pop.dismiss()
        else if (!pop.cancelClose()) opener.show()
    }

    Shortcut { sequence: "Escape"; onActivated: root.reply(false) }

    Process {
        id: agent
        command: [Quickshell.env("HOME") + "/.local/bin/rp-agent"]
        running: true
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                const msg = JSON.parse(line)
                root.queue = msg.close !== undefined
                    ? root.queue.filter(q => q.id !== msg.close)
                    : root.queue.concat([msg])
            }
        }
        stderr: SplitParser { onRead: line => console.warn(line) }
        onExited: { root.queue = []; restart.start() }
    }
    Timer { id: restart; interval: 5000; onTriggered: agent.running = true }

    function reply(ok) {
        if (!current) return
        agent.write(JSON.stringify({ id: current.id, ok: ok, values: values }) + "\n")
        queue = queue.slice(1)
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(Colors.scrim, 0.35 * card.opacity)
        MouseArea { anchors.fill: parent }
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: 440
        height: col.implicitHeight + 56
        radius: Style.radiusXL
        color: Style.glass(Colors.surfaceContainer, 0.96)
        border.width: 1
        border.color: Qt.alpha(Colors.outlineVariant, 0.8)
        focus: true
        Keys.onReturnPressed: root.reply(true)
        Keys.onEnterPressed: root.reply(true)

        Column {
            id: col
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 28 }
            spacing: 14

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.current?.source === "network" ? "󰖩" : "󰂯"
                font.family: Style.iconFont
                width: Math.round(font.pixelSize * 1.3)
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: 32
                color: Colors.primary
            }
            SLabel {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: root.current?.message ?? ""
            }
            SLabel {
                visible: text !== ""
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: root.current?.code ?? ""
                font.pixelSize: 30
                font.letterSpacing: 6
            }
            Repeater {
                model: root.current?.fields ?? []
                STextBox {
                    required property var modelData
                    required property int index
                    width: col.width
                    password: root.current?.source === "network"
                    placeholder: modelData.label
                    commitOnBlur: false
                    onEdited: v => root.values[modelData.key] = v
                    Component.onCompleted: if (index === 0) inputItem.forceActiveFocus()
                }
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 10
                SButton { text: "Cancel"; flat: true; onClicked: root.reply(false) }
                SButton { text: root.current?.button ?? "OK"; onClicked: root.reply(true) }
            }
        }
    }
}
