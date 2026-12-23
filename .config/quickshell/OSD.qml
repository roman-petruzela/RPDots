import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import QtQuick
import "Colors.js" as Colors
import qs

Item {
    id: root

    property var niri
    property string osdType: ""
    property real osdValue: 0
    property string osdLabel: ""
    property bool osdMuted: false
    property string osdIcon: ""
    property bool osdWarn: false
    readonly property bool labelled: osdType === "keyboard" || osdType === "device"
    property bool showing: false
    property string outName: ""

    readonly property PwNode sink: Pipewire.defaultAudioSink
    PwObjectTracker { objects: root.sink ? [root.sink] : [] }

    function present(type, value, muted, label) {
        const same = showing && osdType === type && osdValue === value && osdMuted === muted
        const edge = type !== "keyboard" && !muted && (value <= 0 || value >= 100)
        if (!showing) {
            const ws = niri ? niri.focusedWorkspace() : null
            outName = ws ? ws.output : ""
        }
        if (osdMuted !== muted && type === osdType) iconPop.restart()
        osdType = type
        osdValue = value
        osdMuted = muted
        osdLabel = label ?? ""
        showing = true
        hideTimer.interval = type === "device" ? 2600 : 900
        hideTimer.restart()
        if (same && edge) bump.restart()
    }

    function triggerVolume() {
        if (!sink || !sink.audio) return
        present("volume", Math.round(sink.audio.volume * 100), sink.audio.muted)
    }
    function presentDevice(icon, label, warn) {
        osdIcon = icon
        osdWarn = warn
        present("device", 0, false, label)
    }
    function triggerBrightness() { brightnessProc.running = false; brightnessProc.running = true }
    function triggerKeyboardLayout() { keyboardLayoutProc.running = false; keyboardLayoutProc.running = true }

    IpcHandler {
        target: "osd-volume"
        function trigger(): void { root.triggerVolume() }
    }
    IpcHandler {
        target: "osd-brightness"
        function trigger(): void { root.triggerBrightness() }
    }
    IpcHandler {
        target: "osd-keyboard-layout"
        function trigger(): void { root.triggerKeyboardLayout() }
    }

    Process {
        id: brightnessProc
        command: [Quickshell.env("HOME") + "/.local/bin/rp-brightness", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                const pct = parseInt(text)
                if (!isNaN(pct)) root.present("brightness", pct, false)
            }
        }
    }

    Process {
        id: keyboardLayoutProc
        command: ["niri", "msg", "--json", "keyboard-layouts"]
        stdout: StdioCollector {
            onStreamFinished: {
                let data
                try { data = JSON.parse(text) } catch (e) { return }
                const name = data.names ? data.names[data.current_idx] : undefined
                if (name) root.present("keyboard", 0, false, name)
            }
        }
    }

    Timer { id: hideTimer; interval: 900; onTriggered: root.showing = false }

    readonly property string icon: {
        if (osdType === "brightness") return osdValue < 34 ? "\u{f00de}" : osdValue < 67 ? "\u{f00df}" : "\u{f00e0}"
        if (osdType === "keyboard") return "\u{f030c}"
        if (osdType === "device") return osdIcon
        if (osdMuted) return "\u{f075f}"
        return osdValue < 34 ? "\u{f057f}" : osdValue < 67 ? "\u{f0580}" : "\u{f057e}"
    }

    PanelWindow {
        id: win
        screen: Quickshell.screens.find(s => s.name === root.outName) ?? Quickshell.screens[0]
        visible: root.showing || pill.opacity > 0
        color: "transparent"
        exclusionMode: ExclusionMode.Normal
        exclusiveZone: 0
        anchors.bottom: true
        margins.bottom: 56
        implicitWidth: root.osdType === "device" ? 480 : 340
        implicitHeight: 64
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "rp-osd"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region {}

        Rectangle {
            id: pill
            readonly property real full: root.labelled
                ? Math.min(win.width - 16, label.implicitWidth + height + 28) : win.width - 16
            x: Math.round((win.width - full) / 2)
            anchors.verticalCenter: parent.verticalCenter
            height: 48
            width: root.showing ? full : height
            radius: height / 2
            color: Style.glass(Colors.surfaceContainer, 0.94)
            border.width: 1
            border.color: Qt.alpha(Colors.outlineVariant, 0.8)
            clip: true
            opacity: root.showing ? 1 : 0

            Behavior on width {
                NumberAnimation {
                    duration: Style.ms(root.showing ? 300 : 200)
                    easing.type: root.showing ? Easing.OutCubic : Easing.InCubic
                }
            }
            Behavior on opacity {
                SequentialAnimation {
                    PauseAnimation { duration: Style.ms(root.showing ? 0 : 140) }
                    NumberAnimation { duration: Style.ms(root.showing ? 120 : 90) }
                }
            }

            SequentialAnimation on scale {
                id: bump
                running: false
                NumberAnimation { to: 1.04; duration: Style.ms(70); easing.type: Easing.OutQuad }
                NumberAnimation { to: 1; duration: Style.ms(180); easing.type: Easing.OutBack; easing.overshoot: 3 }
            }

            Rectangle {
                id: fill
                visible: !root.labelled
                height: parent.height
                radius: height / 2
                width: Math.min(pill.width, parent.height + (pill.full - parent.height) * Math.max(0, Math.min(100, root.osdMuted ? 0 : root.osdValue)) / 100)
                color: root.osdMuted ? Colors.outline : Colors.primary
                Behavior on width { NumberAnimation { duration: Style.fast; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: Style.fast } }
            }

            Rectangle {
                visible: root.labelled
                width: parent.height; height: parent.height
                radius: height / 2
                color: root.osdType === "device" && root.osdWarn ? Colors.errorColor : Colors.primary
            }

            Text {
                id: iconText
                width: pill.height; height: pill.height
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: root.icon
                font.family: Style.iconFont
                font.pixelSize: 20
                color: root.osdMuted ? Colors.surface : root.osdType === "device" && root.osdWarn ? Colors.surface : Colors.onPrimary
                SequentialAnimation on scale {
                    id: iconPop
                    running: false
                    NumberAnimation { to: 0.7; duration: Style.ms(70); easing.type: Easing.InQuad }
                    NumberAnimation { to: 1; duration: Style.ms(200); easing.type: Easing.OutBack; easing.overshoot: 2.5 }
                }
            }

            Text {
                id: label
                visible: root.labelled
                anchors { left: parent.left; leftMargin: pill.height + 12; verticalCenter: parent.verticalCenter }
                text: root.osdLabel
                font.family: Style.textFont
                font.pixelSize: Style.callout
                font.weight: Font.Medium
                color: Colors.onSurface
            }

            Text {
                visible: !root.labelled
                anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
                opacity: pill.width > pill.full * 0.6 ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Style.fast } }
                text: root.osdMuted ? "Muted" : Math.round(root.osdValue)
                font.family: Style.textFont
                font.pixelSize: Style.callout
                font.weight: Font.Medium
                color: fill.width > pill.width - 44 ? Colors.onPrimary : Colors.onSurface
            }
        }
    }
}
