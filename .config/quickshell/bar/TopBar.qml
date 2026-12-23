import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import QtQuick
import QtQuick.Effects
import "../Colors.js" as Colors
import qs

PanelWindow {
    id: bar

    required property var modelData
    required property var barData
    required property var niri
    required property var devices
    screen: modelData

    readonly property string output: modelData.name
    readonly property var hiddenTray: []
    readonly property bool hasTray: SystemTray.items.values.some(i => !hiddenTray.includes(i.id))
    readonly property int barHeight: 36
    readonly property int pillHeight: 28
    readonly property int edge: 8
    readonly property int gap: 6
    readonly property int animFast: Style.fast
    readonly property int animMove: Style.normal
    color: "transparent"
    anchors { left: true; right: true; top: true }
    implicitHeight: barHeight
    exclusiveZone: barHeight
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "rp-bar"

    BackgroundEffect.blurRegion: Region { item: barBg }
    Rectangle {
        id: barBg
        anchors.fill: parent
        color: Style.glass(Colors.surface, 0.84)
        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 1
            color: Qt.alpha(Colors.outlineVariant, 0.6)
        }
    }

    function anchorFor(key) {
        const it = ({ network: netItem, audio: volItem, power: batt })[key]
        return it && it.visible ? it.mapToItem(null, it.width / 2, 0).x : -1
    }

    function sh(cmd) { Quickshell.execDetached(["bash", "-c", cmd]) }
    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/"

    readonly property var workspaces: {
        if (!niri) return []
        niri.revision
        return Object.values(niri.workspaces)
            .filter(w => w.output === output)
            .filter(w => w.is_active || Object.values(niri.windows).some(x => x.workspace_id === w.id))
            .sort((a, b) => a.idx - b.idx)
    }
    readonly property var activeWindow: {
        if (!niri) return null
        niri.revision
        const ws = Object.values(niri.workspaces).find(w => w.output === output && w.is_active)
        return ws && ws.active_window_id != null ? niri.windows[ws.active_window_id] : null
    }
    readonly property string windowTitle: {
        const t = activeWindow ? (activeWindow.title || activeWindow.app_id || "") : ""
        return t.length > 50 ? t.slice(0, 49) + "…" : t
    }
    readonly property string windowApp: activeWindow?.app_id ? niri.appName(activeWindow.app_id) : ""

    component Pill: Rectangle {
        id: pill
        default property alias content: row.data
        property int pad: 8
        property bool clickable: false
        property int buttons: Qt.LeftButton
        readonly property bool hovered: pillArea.containsMouse
        signal clicked()
        signal buttonClicked(int button)
        implicitWidth: row.implicitWidth + 2 * pad
        width: implicitWidth
        height: bar.pillHeight
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        radius: Style.radiusS
        color: clickable && hovered ? Qt.alpha(Colors.onSurface, 0.1) : "transparent"
        Behavior on color { ColorAnimation { duration: bar.animFast } }
        MouseArea {
            id: pillArea
            anchors.fill: parent
            enabled: pill.clickable
            hoverEnabled: true
            acceptedButtons: pill.buttons
            cursorShape: Qt.PointingHandCursor
            onClicked: e => { if (e.button === Qt.LeftButton) pill.clicked(); pill.buttonClicked(e.button) }
        }
        Row {
            id: row
            anchors.centerIn: parent
            height: parent.height
            spacing: 12
        }
    }

    component Item_: Item {
        id: it
        property string tip: ""
        property string icon: ""
        property string value: ""
        property color iconColor: Colors.onSurfaceVariant
        property color baseColor: Colors.onSurface
        property alias font: valueText.font
        readonly property color fg: area.containsMouse && clickable ? Colors.primary : baseColor
        implicitWidth: row.implicitWidth
        implicitHeight: row.implicitHeight
        property bool clickable: false
        signal leftClicked()
        signal rightClicked()
        signal middleClicked()
        signal wheel(int dir)
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        Row {
            id: row
            spacing: 5
            Text {
                visible: it.icon !== ""
                anchors.verticalCenter: parent.verticalCenter
                width: 16
                horizontalAlignment: Text.AlignHCenter
                text: it.icon
                font.family: Style.iconFont
                font.pixelSize: 14
                color: it.iconColor
            }
            Text {
                id: valueText
                visible: text !== ""
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: it.value
                font.family: Style.iconFont
                font.pixelSize: Style.body
                color: it.fg
                Behavior on color { ColorAnimation { duration: bar.animFast } }
            }
        }
        MouseArea {
            id: area
            anchors.fill: parent
            anchors.margins: -4
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            cursorShape: it.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: e => {
                if (e.button === Qt.LeftButton) it.leftClicked()
                else if (e.button === Qt.RightButton) it.rightClicked()
                else it.middleClicked()
            }
            onWheel: e => it.wheel(e.angleDelta.y > 0 ? 1 : -1)
        }
        BarTooltip { target: it; text: it.tip; wanted: area.containsMouse && it.tip !== "" }
    }

    TrayMenu { id: trayMenu }
    TrayPopup { id: trayPopup; target: trayItem; hidden: bar.hiddenTray; trayMenu: trayMenu }
    ClockPopup { id: clockPopup; target: center; targetHovered: clockHover.hovered }
    DrivesPopup { id: drivesPopup; target: drivesItem; devices: bar.devices; targetHovered: drivesArea.containsMouse }

    Row {
        id: left
        anchors { left: parent.left; leftMargin: bar.edge; verticalCenter: parent.verticalCenter }
        spacing: bar.gap
        width: Math.min(implicitWidth, center.x - bar.gap - bar.edge)
        clip: true

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Repeater {
                model: ScriptModel { values: bar.workspaces.map(w => w.id) }
                ColumnStrip {
                    required property var modelData
                    niri: bar.niri
                    workspaceId: modelData
                    screenWidth: bar.modelData.width
                    height: bar.pillHeight
                    onClicked: bar.sh("niri msg action focus-monitor " + bar.output
                                      + " && niri msg action focus-workspace " + workspace.idx)
                }
            }
        }

        Pill {
            id: titlePill
            visible: bar.windowTitle !== ""
            HoverHandler { id: titleHover }
            BarTooltip { target: titlePill; text: bar.windowApp; wanted: titleHover.hovered }
            // Slides up on a window switch only; a title changing in place just updates.
            Item {
                id: swap
                property var winId
                property string current
                property real t: 1
                function sync() {
                    const id = bar.activeWindow?.id ?? 0
                    if (id !== winId) {
                        winId = id
                        leaving.text = current
                        slide.restart()
                    }
                    current = bar.windowTitle
                }
                Component.onCompleted: sync()
                Connections {
                    target: bar
                    function onWindowTitleChanged() { Qt.callLater(swap.sync) }
                    function onActiveWindowChanged() { Qt.callLater(swap.sync) }
                }
                NumberAnimation { id: slide; target: swap; property: "t"; from: 0; to: 1; duration: Style.normal; easing.type: Easing.OutCubic }

                width: entering.implicitWidth
                height: parent.height
                clip: true
                Behavior on width { NumberAnimation { duration: Style.normal; easing.type: Easing.OutCubic } }

                Text {
                    id: leaving
                    y: (swap.height - height) / 2 - swap.t * swap.height
                    opacity: 1 - swap.t
                    font: entering.font
                    color: entering.color
                }
                Text {
                    id: entering
                    y: (swap.height - height) / 2 + (1 - swap.t) * swap.height
                    opacity: swap.t
                    text: swap.current
                    font.family: Style.textFont
                    font.pixelSize: Style.body
                    color: Colors.onSurface
                }
            }
        }

        Text {
            visible: bar.barData.cava !== ""
            anchors.verticalCenter: parent.verticalCenter
            leftPadding: 2
            text: bar.barData.cava
            font.family: Style.monoFont
            font.pixelSize: Style.footnote
            color: Colors.primary
            layer.enabled: true
            layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "#000000"; shadowOpacity: 0.85; shadowBlur: 0.5; shadowVerticalOffset: 1 }
        }
        Pill {
            id: mediaPill
            readonly property var p: bar.barData.player
            readonly property string track: {
                if (!p) return ""
                const a = p.trackArtist || "", t = p.trackTitle || p.identity || ""
                return a !== "" && t !== "" ? a + " – " + t : a + t
            }
            visible: track !== ""
            clickable: true
            opacity: bar.barData.playing ? 1 : 0.6
            Behavior on opacity { NumberAnimation { duration: bar.animFast } }
            buttons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onButtonClicked: b => {
                const p = mediaPill.p
                if (!p) return
                if (b === Qt.RightButton) bar.sh(bar.bin + "rp-shell dashboard open")
                else if (b === Qt.MiddleButton) { if (p.canGoNext) p.next() }
                else if (p.canTogglePlaying) p.togglePlaying()
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: bar.barData.playing ? "\u{f03e4}" : "\u{f040a}"
                font.family: Style.iconFont
                width: Math.round(font.pixelSize * 1.3)
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: Style.body
                color: Colors.primary
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, 280)
                elide: Text.ElideRight
                text: mediaPill.track
                font.family: Style.textFont
                font.pixelSize: Style.body
                color: Colors.onSurface
            }
        }
    }

    property var now: new Date()
    FileView {
        id: rpSettings
        path: Quickshell.env("HOME") + "/.config/niri-rice/settings.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    }
    readonly property string clockFormat: {
        try { return JSON.parse(rpSettings.text())["bar.clock"] || "dd.MM. HH:mm" } catch (e) { return "dd.MM. HH:mm" }
    }
    readonly property bool showClaude: {
        try { return JSON.parse(rpSettings.text())["bar.claude"] !== false } catch (e) { return true }
    }
    Timer { interval: 1000; running: true; repeat: true; onTriggered: bar.now = new Date() }

    Pill {
        id: center
        anchors.centerIn: parent
        HoverHandler { id: clockHover }
        pad: 14
        clickable: true
        onClicked: clockPopup.toggle()
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.formatDateTime(bar.now, bar.clockFormat)
            font.family: Style.textFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: Style.callout
            font.weight: Font.DemiBold
            color: Colors.onSurface
        }
    }

    Row {
        id: right
        anchors { right: parent.right; rightMargin: bar.edge; verticalCenter: parent.verticalCenter }
        spacing: bar.gap
        layoutDirection: Qt.LeftToRight
        width: Math.min(implicitWidth, bar.width - (center.x + center.width) - bar.gap - bar.edge)
        clip: true

        Pill {
            Item_ {
                id: netItem
                value: bar.barData.network.text ?? ""
                tip: bar.barData.network.tooltip ?? ""
                baseColor: Colors.tertiary
                font.pixelSize: Style.footnote
                clickable: true
                onLeftClicked: bar.sh(bar.bin + "rp-shell network toggle")
            }
            Item_ {
                visible: (bar.barData.vpn.text ?? "") !== ""
                value: bar.barData.vpn.text ?? ""
                tip: bar.barData.vpn.tooltip ?? ""
                baseColor: (bar.barData.vpn.class ?? []).includes("active") ? Colors.tertiary : Qt.alpha(Colors.tertiary, 0.4)
                font.pixelSize: Style.footnote
                clickable: true
                onLeftClicked: bar.sh("command -v protonvpn-app >/dev/null && exec protonvpn-app || exec " + bar.bin + "rp-shell network toggle")
            }
        }

        Pill {
            visible: bar.showClaude && (bar.barData.claude.text ?? "") !== ""
            Item_ {
                readonly property string cls: bar.barData.claude.class ?? ""
                icon: "\u{f09d1}"; value: bar.barData.claude.text ?? ""
                iconColor: cls === "crit" || cls === "error" ? Colors.errorColor : cls === "warn" ? Colors.tertiary : Colors.primary
                baseColor: cls === "crit" || cls === "error" ? Colors.errorColor : Colors.onSurface
                tip: bar.barData.claude.tooltip ?? ""
                clickable: true
                onLeftClicked: bar.sh("kitty -e tokenusage tui")
            }
        }

        Pill {
            Item_ {
                icon: "\uf4bc"; value: bar.barData.cpu + "%"; iconColor: Colors.secondary
                tip: {
                    const c = bar.barData.cores
                    let lines = ["CPU " + bar.barData.cpu + " %   ·   load " + bar.barData.load, ""]
                    const half = Math.ceil(c.length / 2)
                    for (let i = 0; i < half; i++) {
                        const a = ("core " + i).padEnd(8) + String(c[i]).padStart(3) + " %"
                        const j = i + half
                        lines.push(j < c.length ? a + "     " + ("core " + j).padEnd(8) + String(c[j]).padStart(3) + " %" : a)
                    }
                    return lines.join("\n")
                }
            }
            Item_ {
                readonly property string raw: bar.barData.gpu.text ?? ""
                icon: raw.split(" ")[0]; value: raw.split(" ").slice(1).join(" ")
                iconColor: Colors.secondary
                tip: bar.barData.gpu.tooltip ?? ""
            }
            Item_ { icon: "\uefc5"; value: bar.barData.mem + "%"; iconColor: Colors.secondary; tip: bar.barData.memTip }
            Item_ {
                icon: "\uf2c9"; value: bar.barData.temp + "°C"
                tip: bar.barData.tempTip
                iconColor: bar.barData.temp >= 85 ? Colors.errorColor : Colors.tertiary
                baseColor: bar.barData.temp >= 85 ? Colors.errorColor : Colors.onSurface
            }
        }

        Pill {
            Item_ {
                id: volItem
                icon: bar.barData.muted ? "\ueee8" : (bar.barData.volume < 34 ? "\uf026" : bar.barData.volume < 67 ? "\uf027" : "\uf028")
                value: bar.barData.muted ? "" : bar.barData.volume + "%"
                iconColor: bar.barData.muted ? Qt.alpha(Colors.onSurfaceVariant, 0.5) : Colors.onSurfaceVariant
                tip: bar.barData.sinkName + "\n" + bar.barData.volume + " %"
                clickable: true
                onLeftClicked: bar.sh(bar.bin + "rp-shell audio toggle")
                onRightClicked: bar.sh(bar.bin + "rp-shell settings sound")
                onMiddleClicked: bar.sh("rp-audio mute")
                onWheel: dir => bar.sh(bar.bin + "volume-osd.sh " + (dir > 0 ? "up" : "down"))
            }
            Item_ {
                id: batt
                visible: bar.barData.hasBattery
                readonly property int pct: bar.barData.batteryPct
                readonly property bool low: !bar.barData.charging && pct <= 30
                icon: bar.barData.charging ? "\uf0e7" : ["\uf244", "\uf243", "\uf242", "\uf241", "\uf240"][Math.min(4, Math.floor(pct / 20))]
                value: pct + "%"
                iconColor: low ? Colors.errorColor : Colors.tertiary
                tip: pct + " %" + (bar.barData.charging ? " · charging" : "") + "\nClick to switch power mode"
                baseColor: low ? Colors.errorColor : Colors.onSurface
                clickable: true
                onLeftClicked: bar.sh(bar.bin + "rp-shell power toggle")
                SequentialAnimation on opacity {
                    running: batt.low && Style.animations
                    loops: Animation.Infinite
                    onRunningChanged: if (!running) batt.opacity = 1
                    NumberAnimation { to: 0.4; duration: batt.pct <= 15 ? 400 : 750 }
                    NumberAnimation { to: 1; duration: batt.pct <= 15 ? 400 : 750 }
                }
            }
            Item_ {
                icon: String.fromCodePoint(0xf00df); value: bar.barData.brightness + "%"; iconColor: Colors.onSurfaceVariant
                onWheel: dir => { bar.sh(bar.bin + "brightness-osd.sh " + (dir > 0 ? "up" : "down")); bar.barData.refreshBrightness() }
            }
        }

        Pill {
            visible: bar.devices.drives.length > 0 || bar.hasTray
            pad: 10
            Item {
                id: drivesItem
                visible: bar.devices.drives.length > 0
                anchors.verticalCenter: parent.verticalCenter
                width: 18; height: 18
                readonly property bool mounted: bar.devices.drives.some(d => d.parts.some(p => p.mount !== ""))
                Text {
                    anchors.centerIn: parent
                    text: "\u{f129e}"
                    font.family: Style.iconFont
                    width: Math.round(font.pixelSize * 1.3)
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: 16
                    color: drivesArea.containsMouse ? Colors.primary : drivesItem.mounted ? Colors.onSurface : Colors.onSurfaceVariant
                    Behavior on color { ColorAnimation { duration: bar.animFast } }
                }
                MouseArea {
                    id: drivesArea
                    anchors.fill: parent
                    anchors.margins: -3
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: e => {
                        if (e.button === Qt.RightButton) bar.sh(bar.bin + "rp-shell settings devices")
                        else drivesPopup.toggle()
                    }
                }
                BarTooltip {
                    target: drivesItem
                    text: bar.devices.drives.map(d => d.name).join("\n")
                    wanted: drivesArea.containsMouse && !drivesPopup.visible
                }
            }
            Item {
                id: trayItem
                visible: bar.hasTray
                anchors.verticalCenter: parent.verticalCenter
                width: chevron.implicitWidth; height: chevron.implicitHeight
                Text {
                    id: chevron
                    text: "\uf078"
                    font.family: Style.iconFont
                    width: Math.round(font.pixelSize * 1.3)
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: Style.footnote
                    rotation: trayPopup.open ? 180 : 0
                    Behavior on rotation { NumberAnimation { duration: bar.animMove; easing.type: Easing.OutCubic } }
                    color: trayArea.containsMouse || trayPopup.open ? Colors.primary : Colors.onSurface
                    Behavior on color { ColorAnimation { duration: bar.animFast } }
                }
                MouseArea {
                    id: trayArea
                    anchors.fill: parent
                    anchors.topMargin: -bar.pillHeight; anchors.bottomMargin: -bar.pillHeight
                    anchors.leftMargin: drivesItem.visible ? -5 : -10; anchors.rightMargin: -10
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: trayPopup.toggle()
                }
            }
        }

        Pill {
            pad: 9
            clickable: true
            onClicked: bar.sh(bar.bin + "rp-shell dashboard toggle")
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "\u{f062e}"
                font.family: Style.iconFont
                width: Math.round(font.pixelSize * 1.3)
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: 17
                color: parent.parent.hovered ? Colors.primary : Colors.onSurface
            }
        }
    }
}
