import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Controls
import "../Colors.js" as Colors

Item {
    id: page
    required property var host

    property var dev: null
    property bool busy: false
    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/rp-devices"

    readonly property var icons: ({
        storage: "\u{f129e}", camera: "\u{f05a0}", printer: "\u{f042a}", phone: "\u{f011c}",
        keyboard: "\u{f030c}", mouse: "\u{f037d}", audio: "\u{f02cb}", bluetooth: "\u{f00af}",
        gamepad: "\u{f0297}", input: "\u{f030c}", network: "\u{f0200}", other: "\u{f11f0}"
    })

    function reload() { proc.running = false; proc.running = true }
    Component.onCompleted: reload()
    Timer { interval: 3000; running: !page.busy; repeat: true; onTriggered: page.reload() }

    Process {
        id: proc
        command: [page.bin, "list"]
        stdout: StdioCollector { onStreamFinished: { try { page.dev = JSON.parse(text) } catch (e) {} } }
    }
    Process {
        id: actProc
        stdout: StdioCollector { id: actOut }
        stderr: StdioCollector { id: actErr }
        onExited: code => {
            page.busy = false
            if (code !== 0) page.host.showError(actErr.text.trim().replace(/^rp-devices: /, "") || "failed")
            else if (actOut.text.trim() && actProc.command[1] === "eject") page.host.showInfo(actOut.text.trim())
            page.reload()
        }
    }
    function act(args) {
        if (busy) return
        busy = true
        actProc.command = [bin].concat(args)
        actProc.running = true
    }

    function human(b) {
        const u = ["B", "KB", "MB", "GB", "TB"]
        let i = 0
        while (b >= 1000 && i < u.length - 1) { b /= 1000; i++ }
        return b.toFixed(i < 3 ? 0 : 1) + " " + u[i]
    }
    function speed(mb) {
        if (mb >= 10000) return "USB 3.2 · " + mb / 1000 + " Gb/s"
        if (mb >= 5000) return "USB 3 · 5 Gb/s"
        if (mb >= 480) return "USB 2 · 480 Mb/s"
        return mb > 0 ? "USB 1 · " + mb + " Mb/s" : ""
    }

    SWheel { flick: flick }
    Flickable {
        id: flick
        anchors.fill: parent
        contentHeight: col.implicitHeight + 32
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: SScrollBar {}

        Column {
            id: col
            width: flick.width - 12
            spacing: 2
            topPadding: 8

            SHeading { text: "REMOVABLE DRIVES" }
            SHint {
                visible: (page.dev?.drives.length ?? 0) === 0
                leftPadding: 14; bottomPadding: 6
                text: "No flash drive, card or external disk connected."
            }
            Repeater {
                model: page.dev?.drives ?? []
                Column {
                    id: drive
                    required property var modelData
                    width: col.width
                    SRow {
                        icon: drive.modelData.bus === "usb" ? "\u{f129e}" : "\u{f02ca}"
                        label: drive.modelData.name
                        hint: page.human(drive.modelData.size) + (drive.modelData.bus ? " · " + drive.modelData.bus.toUpperCase() : "")
                        SButton {
                            icon: "\u{f01ea}"; text: "Eject"
                            busy: page.busy
                            onClicked: page.act(["eject", drive.modelData.disk])
                        }
                    }
                    Repeater {
                        model: drive.modelData.parts
                        SRow {
                            id: part
                            required property var modelData
                            readonly property bool mounted: modelData.mount !== ""
                            icon: mounted ? "\u{f0770}" : "\u{f0256}"
                            label: modelData.label
                            hint: modelData.fs + " · " + page.human(modelData.size) + " · "
                                  + (mounted ? modelData.mount : "not mounted")
                            Row {
                                spacing: 8
                                SButton {
                                    anchors.verticalCenter: parent.verticalCenter
                                    icon: "\u{f024b}"; text: "Open"
                                    onClicked: Quickshell.execDetached([page.bin, "open", part.modelData.dev])
                                }
                                SButton {
                                    anchors.verticalCenter: parent.verticalCenter
                                    icon: part.mounted ? "\u{f033a}" : "\u{f0339}"
                                    text: part.mounted ? "Unmount" : "Mount"
                                    busy: page.busy
                                    onClicked: page.act([part.mounted ? "unmount" : "mount", part.modelData.dev])
                                }
                            }
                        }
                    }
                }
            }

            SHeading { text: "USB DEVICES" }
            Repeater {
                model: page.dev?.usb ?? []
                SRow {
                    required property var modelData
                    icon: page.icons[modelData.kind] ?? page.icons.other
                    label: modelData.name
                    hint: [modelData.vendor, modelData.id, page.speed(modelData.speed)].filter(x => x).join(" · ")
                }
            }
        }
    }
}
