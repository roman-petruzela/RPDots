import Quickshell
import Quickshell.Io
import QtQuick

Column {
    id: ed
    required property string bin
    required property string uuid
    property var conf: null
    signal save(var args)

    visible: conf !== null

    Process {
        running: true
        command: [ed.bin, "get", ed.uuid]
        stdout: StdioCollector {
            onStreamFinished: { try { ed.conf = JSON.parse(text) } catch (e) {} }
        }
    }

    SRow {
        label: "Manual address"
        hint: "Off: address comes from DHCP."
        SToggle {
            checked: ed.conf?.method === "manual"
            onToggled: v => ed.conf = Object.assign({}, ed.conf, { method: v ? "manual" : "auto" })
        }
    }
    SRow {
        visible: ed.conf?.method === "manual"
        label: "Address"
        STextBox { id: address; value: ed.conf?.address ?? ""; placeholder: "192.168.1.10/24" }
    }
    SRow {
        visible: ed.conf?.method === "manual"
        label: "Gateway"
        STextBox { id: gateway; value: ed.conf?.gateway ?? ""; placeholder: "192.168.1.1" }
    }
    SRow {
        label: "DNS"
        hint: "Empty: from DHCP. Comma-separated."
        STextBox { id: dns; value: ed.conf?.dns ?? "" }
    }
    SRow {
        label: "Proxy auto-config URL"
        hint: "Empty: no proxy."
        STextBox { id: pac; value: ed.conf?.pac ?? "" }
    }
    SRow {
        label: ""
        SButton {
            icon: "󰄬"; text: "Save"
            onClicked: ed.save(["set", ed.uuid, ed.conf.method, address.text, gateway.text, dns.text, pac.text])
        }
    }
}
