import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import QtQuick
import "../Colors.js" as Colors
import qs

Item {
    id: root
    property var caffeine
    property bool polling: false

    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/"
    readonly property var adapter: Bluetooth.defaultAdapter

    property bool wifi: false
    property string ssid: ""
    property bool airplane: false
    property bool dnd: false
    property bool night: false
    property string power: ""
    property string busyKey: ""
    implicitHeight: layout.implicitHeight

    onPollingChanged: if (polling) refresh()
    function refresh() { stateProc.running = false; stateProc.running = true }

    Process {
        id: stateProc
        command: ["bash", "-c", `
            echo "wifi=$(nmcli radio wifi 2>/dev/null)"
            echo "ssid=$(nmcli -t -f NAME,TYPE connection show --active 2>/dev/null | awk -F: '$2 == "802-11-wireless" { print $1; exit }')"
            rfkill list 2>/dev/null | grep -q 'Soft blocked: no' && echo air=off || echo air=on
            echo "dnd=$(rp-settings get notify.dnd)"
            echo "night=$(rp-settings get nightlight.enabled)"
            echo "power=$(rp-power status 2>/dev/null | awk '/^režim:/ { print $2 }')"
        `]
        environment: ({ PATH: root.bin + ":" + Quickshell.env("PATH") })
        stdout: StdioCollector {
            onStreamFinished: {
                const v = {}
                for (const l of text.split("\n")) { const i = l.indexOf("="); if (i > 0) v[l.slice(0, i)] = l.slice(i + 1) }
                root.wifi = v.wifi === "enabled"
                root.ssid = v.ssid || ""
                root.airplane = v.air === "on"
                root.dnd = v.dnd === "true"
                root.night = v.night === "true"
                root.power = v.power || ""
                root.busyKey = ""
            }
        }
    }

    Process {
        id: action
        onExited: root.refresh()
    }
    function run(key, cmd) {
        root.busyKey = key
        action.command = cmd
        action.running = true
    }

    readonly property bool turbo: power === "turbo"
    readonly property var powerModes: [
        { id: "battery", label: "Battery" }, { id: "balanced", label: "Balanced" }, { id: "gaming", label: "Gaming" }
    ].concat(turbo ? [{ id: "turbo", label: "Turbo" }] : [])

    function setPower(id) {
        if (power === id || busyKey === "power") return
        power = id
        run("power", [bin + "rp-power", id])
    }

    Column {
        id: layout
        width: parent.width
        spacing: 8

        Row {
            spacing: 8
            DashTile {
                width: (layout.width - 8) / 2
                wide: true
                icon: root.wifi ? "\u{f05a9}" : "\u{f05aa}"
                label: "Wi-Fi"
                detail: root.wifi ? (root.ssid || "Not connected") : "Off"
                active: root.wifi
                busy: root.busyKey === "wifi"
                onClicked: root.run("wifi", [root.bin + "rp-net", "wifi", root.wifi ? "off" : "on"])
            }
            DashTile {
                width: (layout.width - 8) / 2
                wide: true
                readonly property bool on: root.adapter ? root.adapter.enabled : false
                readonly property var device: root.adapter ? root.adapter.devices.values.find(d => d.connected) : null
                icon: on ? "\u{f00af}" : "\u{f00b2}"
                label: "Bluetooth"
                detail: !on ? "Off" : device ? device.name : "On"
                active: on
                onClicked: if (root.adapter) root.adapter.enabled = !root.adapter.enabled
            }
        }

        Row {
            id: small
            spacing: 8
            readonly property real cellW: (layout.width - 24) / 4
            DashTile {
                width: small.cellW
                icon: root.dnd ? "\u{f009b}" : "\u{f009a}"
                label: "Silent"
                active: root.dnd
                busy: root.busyKey === "dnd"
                onClicked: root.run("dnd", [root.bin + "rp-settings", "set", "notify.dnd", root.dnd ? "false" : "true"])
            }
            DashTile {
                width: small.cellW
                icon: root.night ? "\u{f0594}" : "\u{f0599}"
                label: "Night light"
                active: root.night
                busy: root.busyKey === "night"
                onClicked: root.run("night", [root.bin + "rp-settings", "set", "nightlight.enabled", root.night ? "false" : "true"])
            }
            DashTile {
                width: small.cellW
                icon: root.airplane ? "\u{f001d}" : "\u{f001e}"
                label: "Airplane"
                active: root.airplane
                busy: root.busyKey === "air"
                onClicked: root.run("air", [root.bin + "rp-net", "airplane", root.airplane ? "off" : "on"])
            }
            DashTile {
                width: small.cellW
                icon: root.caffeine && root.caffeine.on ? "\u{f0176}" : "\u{f0faa}"
                label: "Stay awake"
                active: root.caffeine ? root.caffeine.on : false
                onClicked: if (root.caffeine) root.caffeine.toggle()
            }
        }

        Rectangle {
            width: parent.width
            height: 34
            radius: Style.radiusS
            color: Colors.surfaceContainerHigh
            opacity: root.busyKey === "power" ? 0.6 : 1

            Row {
                id: modes
                anchors { fill: parent; margins: 3 }
                Repeater {
                    model: root.powerModes
                    Rectangle {
                        id: seg
                        required property var modelData
                        readonly property bool selected: root.power === modelData.id
                        width: modes.width / root.powerModes.length
                        height: modes.height
                        radius: Style.radiusS - 3
                        color: selected ? Colors.primaryContainer
                             : segArea.containsMouse ? Colors.surfaceContainerHighest : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: seg.modelData.label
                            font.family: Style.textFont
                            font.pixelSize: Style.footnote
                            font.weight: seg.selected ? Font.DemiBold : Font.Normal
                            color: seg.selected ? Colors.onPrimaryContainer : Colors.onSurfaceVariant
                        }
                        KeyArea { name: seg.modelData.label + " power mode"; checked: seg.selected; onActivated: root.setPower(seg.modelData.id) }
                        MouseArea {
                            id: segArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: e => {
                                if (e.button === Qt.RightButton) Quickshell.execDetached([root.bin + "rp-shell", "power", "open"])
                                else root.setPower(seg.modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }
}
