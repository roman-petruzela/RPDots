import Quickshell
import Quickshell.Io
import QtQuick

Scope {
    id: svc

    property var osd
    property var drives: []
    property string error: ""
    property bool busy: false
    property real ejectedAt: 0
    property var pending: []
    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/rp-devices"

    readonly property var icons: ({
        storage: "\u{f129e}", camera: "\u{f05a0}", printer: "\u{f042a}", phone: "\u{f011c}",
        keyboard: "\u{f030c}", mouse: "\u{f037d}", audio: "\u{f02cb}", bluetooth: "\u{f00af}",
        gamepad: "\u{f0297}", input: "\u{f030c}", network: "\u{f0200}", other: "\u{f11f0}",
        drive: "\u{f02ca}", many: "\u{f0fb0}"
    })
    function icon(kind) { return icons[kind] ?? icons.other }

    function refresh() { listProc.running = false; listProc.running = true }
    function run(args) {
        if (busy) return
        error = ""
        busy = true
        actProc.eject = args[0] === "eject"
        actProc.command = [bin].concat(args)
        actProc.running = true
    }

    Component.onCompleted: refresh()

    Process {
        id: listProc
        command: [svc.bin, "drives"]
        stdout: StdioCollector {
            onStreamFinished: {
                let next
                try { next = JSON.parse(text) } catch (e) { return }
                const lost = svc.drives.filter(d => d.parts.some(p => p.mount !== "") && !next.some(n => n.disk === d.disk))
                if (lost.length && svc.osd) svc.osd.presentDevice(svc.icon("drive"), lost[0].name + " removed without ejecting", true)
                svc.drives = next
            }
        }
    }

    Process {
        id: actProc
        property bool eject: false
        stderr: StdioCollector { id: actErr }
        onExited: code => {
            svc.busy = false
            if (code !== 0) svc.error = actErr.text.trim().replace(/^rp-devices: /, "") || "failed"
            else if (eject) svc.ejectedAt = Date.now()
            svc.refresh()
        }
    }

    Process {
        id: watchProc
        running: true
        command: [svc.bin, "watch"]
        stdout: SplitParser {
            onRead: line => {
                let ev
                try { ev = JSON.parse(line) } catch (e) { return }
                if (ev.event === "block") { settle.restart(); return }
                svc.pending = svc.pending.concat([ev])
                coalesce.restart()
            }
        }
        onExited: restartWatch.start()
    }
    Timer {
        id: coalesce
        interval: 300
        onTriggered: {
            const evs = svc.pending, add = evs.every(e => e.event === "add")
            svc.pending = []
            if (!svc.osd || !evs.length) return
            if (!add && evs.length === 1 && evs[0].kind === "storage" && Date.now() - svc.ejectedAt < 10000) {
                svc.osd.presentDevice(svc.icon("storage"), evs[0].name + " · safe to remove", false)
                return
            }
            const what = evs.length === 1 ? evs[0].name : evs.length + " devices"
            svc.osd.presentDevice(evs.length === 1 ? svc.icon(evs[0].kind) : svc.icons.many,
                                  (add ? "Connected · " : "Disconnected · ") + what, !add)
        }
    }
    Timer { id: restartWatch; interval: 3000; onTriggered: watchProc.running = true }
    Timer { id: settle; interval: 400; onTriggered: { svc.refresh(); late.restart() } }
    Timer { id: late; interval: 2500; onTriggered: svc.refresh() }
    Timer { interval: 10000; running: svc.drives.length > 0; repeat: true; onTriggered: svc.refresh() }
}
