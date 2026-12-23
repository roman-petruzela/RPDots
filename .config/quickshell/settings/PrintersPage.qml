import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Controls
import "../Colors.js" as Colors

Item {
    id: page
    required property var host

    property var pr: null
    property var found: null
    property string optionsFor: ""
    property var options: []

    function showOptions(name) {
        optionsFor = optionsFor === name ? "" : name
        options = []
        optProc.running = false
        optProc.command = [Quickshell.env("HOME") + "/.local/bin/rp-sys", "printer-options", name]
        optProc.running = optionsFor !== ""
    }

    Process {
        id: optProc
        stdout: StdioCollector { onStreamFinished: { try { page.options = JSON.parse(text) } catch (e) {} } }
    }
    Process {
        id: findProc
        command: [Quickshell.env("HOME") + "/.local/bin/rp-sys", "printer-discover"]
        stdout: StdioCollector { onStreamFinished: { try { page.found = JSON.parse(text) } catch (e) {} } }
    }
    Process {
        id: addProc
        stdout: StdioCollector { onStreamFinished: if (text.trim()) page.host.showInfo(text.trim()) }
        stderr: StdioCollector { onStreamFinished: if (text.trim()) page.host.showError(text.trim()) }
        onExited: page.reload()
    }

    function reload() { proc.running = false; proc.running = true }
    Component.onCompleted: reload()
    Timer { interval: 5000; running: true; repeat: true; onTriggered: page.reload() }

    Process {
        id: proc
        command: [Quickshell.env("HOME") + "/.local/bin/rp-sys", "printers"]
        stdout: StdioCollector { onStreamFinished: { try { page.pr = JSON.parse(text) } catch (e) {} } }
    }
    Process {
        id: actProc
        stdout: StdioCollector { onStreamFinished: if (text.trim()) page.host.showInfo(text.trim()) }
        onExited: page.reload()
    }
    function printer(args) {
        actProc.running = false
        actProc.command = [Quickshell.env("HOME") + "/.local/bin/rp-sys", "printer"].concat(args)
        actProc.running = true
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

            SHint {
                visible: page.pr !== null && !page.pr.cups
                leftPadding: 14; bottomPadding: 8
                color: Colors.errorColor
                text: "The CUPS service isn't running — printing won't work."
            }

            SHeading { text: "Printers" }
            SHint {
                visible: (page.pr?.printers.length ?? 0) === 0
                leftPadding: 14; bottomPadding: 6
                text: "No printers set up."
            }
            Repeater {
                model: page.pr?.printers ?? []
                Column {
                    id: printerItem
                    required property var modelData
                    width: col.width
                SRow {
                    icon: "󰐪"
                    label: printerItem.modelData.name + (printerItem.modelData.default ? "  ·  default" : "")
                    hint: printerItem.modelData.state
                    Row {
                        spacing: 8
                        SButton {
                            visible: !printerItem.modelData.default
                            anchors.verticalCenter: parent.verticalCenter
                            icon: "󰄬"; text: "Make default"
                            onClicked: page.printer(["default", printerItem.modelData.name])
                        }
                        SButton {
                            anchors.verticalCenter: parent.verticalCenter
                            icon: "󰒓"; text: "Options"
                            onClicked: page.showOptions(printerItem.modelData.name)
                        }
                        SButton {
                            anchors.verticalCenter: parent.verticalCenter
                            danger: true
                            icon: "󰆴"; text: ""; label: "Remove printer"
                            onClicked: page.printer(["remove", printerItem.modelData.name])
                        }
                        SButton {
                            anchors.verticalCenter: parent.verticalCenter
                            icon: "󰐪"; text: "Test page"
                            onClicked: page.printer(["test", printerItem.modelData.name])
                        }
                    }
                }
                Repeater {
                    model: page.optionsFor === printerItem.modelData.name ? page.options : []
                    SRow {
                        id: opt
                        required property var modelData
                        label: modelData.label
                        SSegmented {
                            options: opt.modelData.values.filter(v => opt.modelData.key !== "PageSize"
                                || v === opt.modelData.value || ["A3", "A4", "A5", "Letter"].includes(v))
                            current: opt.modelData.value
                            onPicked: v => {
                                page.printer(["set", page.optionsFor, opt.modelData.key, v])
                                page.options = page.options.map(o => o.key === opt.modelData.key ? Object.assign({}, o, { value: v }) : o)
                            }
                        }
                    }
                }
                }
            }

            SHeading { text: "Print queue" }
            SHint {
                visible: (page.pr?.jobs.length ?? 0) === 0
                leftPadding: 14; bottomPadding: 6
                text: "Nothing waiting to print."
            }
            Repeater {
                model: page.pr?.jobs ?? []
                SRow {
                    required property var modelData
                    label: modelData.id
                    hint: modelData.user + " · " + modelData.date
                }
            }
            SRow {
                visible: (page.pr?.jobs.length ?? 0) > 0
                label: "Cancel all jobs"
                SButton {
                    danger: true
                    icon: "󰜺"; text: "Cancel all"
                    onClicked: page.printer(["cancel", page.pr.default])
                }
            }

            SHeading { text: "Set up" }
            SRow {
                label: "Add a printer"
                hint: page.found && page.found.length === 0 ? "Nothing found. Is it on and on the same network?" : "Looks for network and USB printers."
                SButton {
                    icon: "󰍉"; text: "Search"
                    busy: findProc.running
                    onClicked: findProc.running = true
                }
            }
            Repeater {
                model: page.found ?? []
                SRow {
                    id: cand
                    required property var modelData
                    label: modelData.name
                    hint: modelData.uri
                    SButton {
                        icon: "󰐕"; text: "Add"
                        busy: addProc.running
                        onClicked: {
                            addProc.command = [Quickshell.env("HOME") + "/.local/bin/rp-sys", "printer-add",
                                               cand.modelData.uri, cand.modelData.id, cand.modelData.name]
                            addProc.running = true
                        }
                    }
                }
            }
            SRow {
                label: "Add by address"
                hint: "For example ipp://192.168.1.20/ipp/print."
                STextBox {
                    width: 280
                    placeholder: "ipp://…"
                    commitOnBlur: false
                    onCommitted: v => {
                        if (v === "") return
                        addProc.command = [Quickshell.env("HOME") + "/.local/bin/rp-sys", "printer-add", v, "", "printer"]
                        addProc.running = true
                        text = ""
                    }
                }
            }
            SRow {
                label: "CUPS web interface"
                hint: "http://localhost:631 — everything CUPS can do."
                SButton { icon: "󰖟"; text: "Open"; onClicked: Quickshell.execDetached(["xdg-open", "http://localhost:631"]) }
            }
        }
    }
}
