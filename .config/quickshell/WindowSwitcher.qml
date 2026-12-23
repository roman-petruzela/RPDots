import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import "Colors.js" as Colors
import qs

PanelWindow {
    id: root

    required property var niri

    readonly property int cardW: 212
    readonly property int cardH: 162
    readonly property int gap: 12
    readonly property int cols: Math.max(1, Math.min(7, items.length,
        Math.floor(((screen?.width ?? 1920) * 0.9 - 36 + gap) / (cardW + gap))))
    readonly property int rows: Math.min(3, Math.ceil(items.length / cols))
    readonly property bool overflow: items.length > cols * rows
    readonly property int pad: 14
    readonly property int mapH: 40

    property var items: []
    property int selected: 0
    property var winAtOpen: null
    property var wsAtOpen: null

    visible: false
    color: "transparent"

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rp-switcher"
    WlrLayershell.keyboardFocus: pop.shown
        ? WlrKeyboardFocus.Exclusive
        : WlrKeyboardFocus.None

    PopAnim { id: pop; window: root; target: panel }
    BackgroundEffect.blurRegion: Region {
        x: pop.blurX; y: pop.blurY; width: pop.blurW; height: pop.blurH
        radius: pop.blurRadius
    }

    function cycle(delta, sameApp) {
        if (!pop.shown) {
            build(sameApp)
            if (items.length === 0) return
            const n = items.length
            const at = items.findIndex(i => i.win.is_focused)
            selected = at < 0 ? (delta > 0 ? 0 : n - 1) : (at + delta + n) % n
            const fw = niri.focusedWorkspace()
            const scr = fw ? Quickshell.screens.find(s => s.name === fw.output) : null
            winAtOpen = focusedWin()?.id ?? null
            wsAtOpen = fw?.id ?? null
            if (!pop.cancelClose()) {
                if (scr) screen = scr
                visible = true
            }
        } else {
            selected = (selected + delta + items.length) % items.length
        }
        grid.positionViewAtIndex(selected, GridView.Contain)
    }

    function hide() { pop.dismiss() }

    function focusedWin() {
        return Object.values(niri.windows).find(w => w.is_focused) ?? null
    }

    Connections {
        target: root.niri
        function onRevisionChanged() {
            if (!pop.shown) return
            const w = root.focusedWin()
            if ((root.niri.focusedWorkspace()?.id ?? null) !== root.wsAtOpen
                    || (w && w.id !== root.winAtOpen)) root.hide()
        }
    }

    Process {
        id: altCheck
        command: [Quickshell.env("HOME") + "/.local/bin/rp-alt-held"]
        onExited: code => { if (code === 1) root.commit() }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.hide()
    }

    function commit() {
        if (!pop.shown) return
        const it = items[selected]
        pop.dismiss()
        if (!it || it.win.is_focused) return
        Quickshell.execDetached(["niri", "msg", "action", "focus-window", "--id", String(it.win.id)])
    }

    // Left to right: monitor, workspace, column, row; floating windows after tiled ones.
    function order(w, ws) {
        const scr = Quickshell.screens.find(s => s.name === ws?.output)
        const pos = w.layout?.pos_in_scrolling_layout
        return [scr?.x ?? 0, scr?.y ?? 0, ws?.idx ?? 0, pos ? pos[0] : Infinity, pos ? pos[1] : 0, w.id]
    }

    function build(sameApp) {
        let wins = Object.values(niri.windows)
        const focused = wins.find(w => w.is_focused)
        if (sameApp && focused) wins = wins.filter(w => w.app_id === focused.app_id)

        const byWs = {}
        for (const w of Object.values(niri.windows))
            (byWs[w.workspace_id] = byWs[w.workspace_id] || []).push(w)
        const multiOutput = new Set(Object.values(niri.workspaces).map(w => w.output)).size > 1

        const out = wins.map(w => {
            const ws = niri.workspaces[w.workspace_id]
            return {
                win: w,
                order: root.order(w, ws),
                app: niri.appName(w.app_id ?? ""),
                icon: niri.appIcon(w.app_id ?? ""),
                title: w.title || "",
                where: ws ? "Workspace " + (ws.name ?? ws.idx) : "",
                output: multiOutput && ws ? niri.outputLabel(ws.output) : "",
                tiles: ws ? niri.minimap(byWs[ws.id] || [], w.id, ws.output, root.cardW - 2 * root.pad, root.mapH) : []
            }
        })
        out.sort((a, b) => {
            const i = a.order.findIndex((v, k) => v !== b.order[k])
            return i < 0 ? 0 : a.order[i] - b.order[i]
        })
        items = out
    }

    Rectangle {
        id: panel
        width: grid.width - root.gap + 36 + (root.overflow ? 12 : 0)
        height: grid.height - root.gap + 36 + (root.overflow ? 16 : 0)
        radius: Style.radiusXL
        color: Style.glass(Colors.surfaceContainer, 0.78)
        border.color: Qt.alpha(Colors.outlineVariant, 0.8)
        border.width: 1
        anchors.centerIn: parent

        readonly property bool winActive: Window.active
        onWinActiveChanged: {
            if (!pop.shown) return
            if (winActive) altCheck.running = true
            else root.hide()
        }

        MouseArea { anchors.fill: parent }

        focus: pop.shown
        Keys.onPressed: event => {
            switch (event.key) {
            case Qt.Key_Tab:
            case Qt.Key_Right:   root.cycle(1); break
            case Qt.Key_Backtab:
            case Qt.Key_Left:    root.cycle(-1); break
            case Qt.Key_Down:    root.cycle(root.cols); break
            case Qt.Key_Up:      root.cycle(-root.cols); break
            case Qt.Key_Return:
            case Qt.Key_Enter:   root.commit(); break
            case Qt.Key_Escape:  root.hide(); break
            default: return
            }
            event.accepted = true
        }
        Keys.onReleased: event => {
            if (event.key === Qt.Key_Alt || event.key === Qt.Key_AltGr) {
                root.commit()
                event.accepted = true
            }
        }

        WheelHandler {
            onWheel: event => root.cycle(event.angleDelta.y > 0 ? -root.cols : root.cols)
        }

        GridView {
            id: grid
            x: 18; y: 18
            width: root.cols * cellWidth
            height: root.rows * cellHeight
            cellWidth: root.cardW + root.gap
            cellHeight: root.cardH + root.gap
            interactive: false
            clip: true
            model: root.items

            delegate: Rectangle {
                id: card
                required property var modelData
                required property int index
                readonly property bool sel: index === root.selected

                width: root.cardW
                height: root.cardH
                radius: Style.radiusL
                color: card.sel
                    ? Qt.alpha(Colors.surfaceContainerHighest, 0.95)
                    : Qt.alpha(Colors.surfaceContainerHigh, 0.5)
                border.width: card.sel ? 2 : 1
                border.color: card.sel ? Colors.primary : Qt.alpha(Colors.onSurface, 0.08)

                Row {
                    id: head
                    x: root.pad; y: root.pad
                    width: parent.width - 2 * root.pad
                    spacing: 10

                    IconImage {
                        implicitSize: 36
                        source: card.modelData.icon
                    }

                    Column {
                        width: parent.width - 46
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        Text {
                            width: parent.width
                            text: card.modelData.app
                            elide: Text.ElideRight
                            font.family: Style.textFont
                            font.pixelSize: Style.callout
                            font.weight: Font.DemiBold
                            color: card.sel ? Colors.primary : Colors.onSurface
                        }
                        Row {
                            spacing: 8
                            Text {
                                text: card.modelData.where
                                font.family: Style.textFont
                                font.pixelSize: Style.caption
                                color: Colors.onSurfaceVariant
                            }
                            Text {
                                visible: text !== ""
                                text: card.modelData.output
                                font.family: Style.textFont
                                font.pixelSize: Style.caption
                                color: Qt.alpha(Colors.onSurfaceVariant, 0.7)
                            }
                        }
                    }
                }

                Text {
                    anchors { top: head.bottom; topMargin: 10; left: parent.left; right: parent.right
                              leftMargin: root.pad; rightMargin: root.pad }
                    text: card.modelData.title
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    font.family: Style.textFont
                    font.pixelSize: Style.footnote
                    lineHeight: 1.15
                    color: Qt.alpha(Colors.onSurface, 0.82)
                }

                Minimap {
                    x: root.pad
                    y: parent.height - root.pad - root.mapH
                    width: parent.width - 2 * root.pad
                    height: root.mapH
                    tiles: card.modelData.tiles
                    niri: root.niri
                    icons: false
                }

                HoverSelect {
                    anchors.fill: parent
                    onMoved: root.selected = card.index
                    onClicked: {
                        root.selected = card.index
                        root.commit()
                    }
                }
            }
        }

        Rectangle {
            visible: root.overflow
            x: grid.x + grid.width - root.gap + 8
            y: grid.y
            width: 3
            height: grid.height - root.gap
            radius: 1.5
            color: Qt.alpha(Colors.onSurface, 0.1)

            Rectangle {
                width: parent.width
                radius: parent.radius
                color: Qt.alpha(Colors.primary, 0.8)
                height: Math.max(12, parent.height * grid.height / Math.max(grid.contentHeight, 1))
                y: (parent.height - height) * grid.contentY
                    / Math.max(grid.contentHeight - grid.height, 1)
            }
        }

        Text {
            visible: root.overflow
            anchors { right: parent.right; bottom: parent.bottom; rightMargin: 20; bottomMargin: 10 }
            text: (root.selected + 1) + " / " + root.items.length
            font.family: Style.textFont
            font.pixelSize: Style.caption
            color: Colors.onSurfaceVariant
        }
    }
}
