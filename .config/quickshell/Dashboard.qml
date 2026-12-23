import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Controls
import "dash"
import "Colors.js" as Colors
import qs

PanelWindow {
    id: root

    visible: false
    color: "transparent"

    anchors { left: true; right: true; top: true; bottom: true }

    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible
        ? WlrKeyboardFocus.OnDemand
        : WlrKeyboardFocus.None

    BackgroundEffect.blurRegion: Region { item: panel }
    mask: Region { x: 0; y: root.barHeight; width: root.width; height: root.height - root.barHeight }

    property int barHeight: 36
    property var barData
    property var caffeine
    property var notify
    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/"

    property var volPending: null
    property var blPending: null
    Process {
        id: volProc
        environment: ({ RP_AUDIO_NO_OSD: "1" })
        onExited: if (root.volPending !== null) root.setVolume(root.volPending)
    }
    Process {
        id: blSet
        onExited: {
            if (root.blPending !== null) root.setBrightness(root.blPending)
            else if (root.barData) root.barData.refreshBrightness()
        }
    }
    Timer {
        id: volumeBeep
        interval: 200
        onTriggered: Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rp-sound", "volume"])
    }
    function setVolume(v) {
        if (volProc.running) { root.volPending = v; return }
        root.volPending = null
        volProc.command = ["rp-audio", "volume", "set", String(v)]
        volProc.running = true
    }
    function setBrightness(v) {
        if (blSet.running) { root.blPending = v; return }
        root.blPending = null
        blSet.command = [root.bin + "rp-brightness", "set", String(v)]
        blSet.running = true
    }
    property real slideX: 380

    Behavior on slideX {
        NumberAnimation { duration: Style.slow; easing.type: Easing.OutCubic }
    }

    property bool closing: false
    Timer {
        id: hideTimer
        interval: Style.slow
        onTriggered: { root.closing = false; root.visible = false; scroll.contentY = 0 }
    }

    onVisibleChanged: {
        if (visible) {
            closing = false
            slideX = 0
        } else {
            slideX = 380
        }
    }

    FocusedOutput { id: opener; window: root }

    function open() {
        if (closing) { closing = false; hideTimer.stop(); slideX = 0; return }
        opener.show()
    }
    function hide() {
        if (!visible || closing) return
        closing = true
        slideX = 380
        hideTimer.restart()
    }
    function toggle() { console.log('DBG toggle vis=' + root.visible + ' closing=' + root.closing); if (root.visible && !root.closing) root.hide(); else root.open() }

    MouseArea {
        anchors.fill: parent
        onClicked: { console.log('DBG outside click'); root.hide() }
    }

    Item {
        anchors.fill: parent
        focus: root.visible
        Keys.onEscapePressed: root.hide()
    }

    Rectangle {
        id: panel
        x: parent.width - width + slideX
        y: 0
        width: 380
        height: parent.height

        color: Style.glass(Colors.surfaceContainer, 0.90)

        Rectangle {
            x: 0; y: 0; width: 1; height: parent.height
            color: Colors.outlineVariant
            opacity: 0.5
        }

        MouseArea { anchors.fill: parent }
        Keys.onEscapePressed: root.hide()

        Item {
            anchors.fill: parent
            anchors.leftMargin: 1
            clip: true

            DashHeader {
                id: header
                anchors { left: parent.left; right: parent.right; top: parent.top }
            }

            Flickable {
                id: scroll
                anchors {
                    left: parent.left; right: parent.right
                    top: header.bottom; bottom: quickActions.top
                    topMargin: 6; bottomMargin: 12
                    leftMargin: 20; rightMargin: 20
                }
                contentHeight: col.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                FocusScroll { flick: scroll }

                Timer { id: wheelLock; interval: 300 }
                NumberAnimation {
                    id: wheelAnim
                    target: scroll; property: "contentY"
                    duration: Style.fast; easing.type: Easing.OutCubic
                }

                Column {
                    id: col
                    width: parent.width
                    spacing: 18

                    WheelHandler {
                        target: null
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: event => {
                            const max = Math.max(0, scroll.contentHeight - scroll.height)
                            const clamp = y => Math.max(0, Math.min(max, y))
                            wheelLock.restart()
                            // Wayland reports mice and touchpads alike; whole notches mean a mouse.
                            if (event.pixelDelta.y === 0 || event.angleDelta.y % 120 === 0) {
                                const from = wheelAnim.running ? wheelAnim.to : scroll.contentY
                                wheelAnim.stop()
                                wheelAnim.to = clamp(from - event.angleDelta.y)
                                wheelAnim.start()
                            } else {
                                wheelAnim.stop()
                                scroll.contentY = clamp(scroll.contentY - event.pixelDelta.y)
                            }
                        }
                    }

                    DashToggles {
                        width: parent.width
                        caffeine: root.caffeine
                        polling: root.visible
                    }

                    Column {
                        width: parent.width
                        spacing: 8

                        DashSlider {
                            width: parent.width
                            visible: !!root.barData
                            name: "Volume"
                            scrolling: wheelLock.running
                            icon: !root.barData ? "" : root.barData.muted ? "\u{f075f}"
                                : root.barData.volume < 34 ? "\u{f057f}" : root.barData.volume < 67 ? "\u{f0580}" : "\u{f057e}"
                            value: root.barData ? root.barData.volume : 0
                            dimmed: root.barData ? root.barData.muted : false
                            onMoved: v => root.setVolume(v)
                            onReleased: v => { root.setVolume(v); volumeBeep.restart() }
                            onIconClicked: Quickshell.execDetached(["rp-audio", "mute", "toggle"])
                        }
                        DashSlider {
                            width: parent.width
                            visible: !!root.barData && root.barData.hasBacklight
                            name: "Brightness"
                            scrolling: wheelLock.running
                            icon: value < 34 ? "\u{f00de}" : value < 67 ? "\u{f00df}" : "\u{f00e0}"
                            value: root.barData ? root.barData.brightness : 0
                            onMoved: v => root.setBrightness(v)
                            onReleased: v => root.setBrightness(v)
                        }
                    }

                    SystemWidget { width: parent.width; active: root.visible }

                    MediaWidget { id: mediaWidget; width: parent.width }

                    DashNotifications { width: parent.width; service: root.notify }
                }
            }

            QuickActionsWidget {
                id: quickActions
                onOpened: root.hide()
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom
                          leftMargin: 20; rightMargin: 20; bottomMargin: 16 }
            }
        }
    }
}
