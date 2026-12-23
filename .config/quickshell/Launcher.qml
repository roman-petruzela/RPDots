import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Controls
import "Colors.js" as Colors
import "settings"
import qs

Scope {
    id: outer

    property var niri
    property bool visible: false
    function open()   { visible = true }
    function hide()   { visible = false }
    function toggle() { visible = !visible }

    property var recent: []
    readonly property var win: {
        niri?.revision
        return Object.values(niri?.windows ?? {}).find(w => w.title === "RPLauncher") ?? null
    }
    readonly property var winScreen: {
        niri?.revision
        const ws = win ? niri.workspaces[win.workspace_id] : null
        return ws ? Quickshell.screens.find(s => s.name === ws.output) ?? null : null
    }
    property var apps: []

    // Icon theme lookups are slow (~15 ms each); resolve lazily per visible row and cache.
    // Resolving all apps up front blocked the main thread for ~4 s at shell startup.
    property var iconCache: ({})
    function appIcon(name) {
        if (!(name in iconCache))
            iconCache[name] = (name ? Quickshell.iconPath(name, true) : "")
                || Quickshell.iconPath("application-x-executable")
        return iconCache[name]
    }

    function loadApps() {
        apps = DesktopEntries.applications.values.filter(a => !a.noDisplay).map(a => ({
            app: a, icon: a.icon,
            sub: a.genericName && a.genericName !== a.name ? a.genericName : (a.comment || "")
        }))
    }

    function launched(id) {
        recent = [id].concat(recent.filter(r => r !== id)).slice(0, 30)
        recentFile.setText(JSON.stringify(recent))
    }

    Component.onCompleted: loadApps()

    Connections {
        target: DesktopEntries.applications
        function onValuesChanged() { outer.loadApps() }
    }

    FileView {
        id: recentFile
        path: Quickshell.env("HOME") + "/.cache/niri-rice/launcher-recent.json"
        printErrors: false
        onLoaded: {
            try { outer.recent = JSON.parse(text()) } catch (e) { outer.recent = [] }
        }
    }

    LazyLoader {
        active: outer.visible && outer.winScreen !== null

        PanelWindow {
            screen: outer.winScreen
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "rp-launcher-catcher"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            color: "transparent"
            mask: Region {
                item: catcher
                Region { item: hole; intersection: Intersection.Subtract }
            }

            Item {
                id: hole
                x: outer.win?.layout.tile_pos_in_workspace_view?.[0] ?? 0
                y: outer.win?.layout.tile_pos_in_workspace_view?.[1] ?? 0
                width: outer.win?.layout.tile_size[0] ?? 0
                height: outer.win?.layout.tile_size[1] ?? 0
            }

            MouseArea {
                id: catcher
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onPressed: outer.hide()
            }
        }
    }

    LazyLoader {
        active: outer.visible

        FloatingWindow {
            id: root

            readonly property int rowH: 44
            readonly property int maxRows: 9
            readonly property int pad: 12

            property var results: []
            property string query: ""
            property int selected: 0
            property var known: ({})

            title: "RPLauncher"
            visible: true
            color: "transparent"
            implicitWidth: 600
            implicitHeight: panel.height
            minimumSize: Qt.size(600, panel.height)
            maximumSize: Qt.size(600, panel.height)
            onClosed: outer.hide()

            BackgroundEffect.blurRegion: Region { item: panel; radius: Style.radiusM }

            function hide() { outer.hide() }

            Component.onCompleted: {
                for (const id in outer.niri?.windows ?? {}) known[id] = true
                refresh()
            }

            Item {
                id: focusWatch
                readonly property bool winActive: Window.active
                property bool wasActive: false
                onWinActiveChanged: {
                    if (winActive) { wasActive = true; lostFocus.stop() }
                    else if (wasActive) { lostFocus.restart(); check() }
                }

                function check() {
                    const wins = Object.values(outer.niri?.windows ?? {})
                    const self = wins.find(w => w.title === "RPLauncher")
                    const focused = wins.find(w => w.is_focused)
                    if (!self || !focused || focused.id === self.id) return
                    lostFocus.stop()
                    if (root.known[focused.id]) outer.hide()
                    else Quickshell.execDetached(["niri", "msg", "action", "focus-window", "--id", String(self.id)])
                }

                Timer {
                    id: lostFocus
                    interval: 300
                    onTriggered: outer.hide()
                }

                Connections {
                    target: outer.niri
                    enabled: lostFocus.running
                    function onRevisionChanged() { focusWatch.check() }
                }
            }

            Connections {
                target: outer
                function onAppsChanged() { root.refresh() }
                function onRecentChanged() { root.refresh() }
            }

            function calc(q) {
                const expr = q.replace(/,/g, ".").replace(/\^/g, "**").replace(/×/g, "*")
                if (!/^[\d\s.+\-*/()%]+$/.test(expr) || !/\d\s*[-+*/%]/.test(expr)) return null
                try {
                    const v = Function("\"use strict\"; return (" + expr + ")")()
                    if (typeof v !== "number" || !isFinite(v)) return null
                    return String(Math.round(v * 1e10) / 1e10)
                } catch (e) {
                    return null
                }
            }

            function score(app, q) {
                const name = (app.name || "").toLowerCase()
                if (name.startsWith(q)) return 100
                if (name.split(/[\s\-_.]+/).some(w => w.startsWith(q))) return 80
                if (name.includes(q)) return 60
                const generic = (app.genericName || "").toLowerCase()
                if (generic.includes(q)) return 45
                if ((app.keywords || []).some(k => k.toLowerCase().startsWith(q))) return 40
                if ((app.comment || "").toLowerCase().includes(q)) return 20
                let i = 0
                for (const c of name) if (c === q[i]) i++
                return i === q.length ? 10 : 0
            }

            function refresh() {
                const q = input.text.trim().toLowerCase()
                query = q
                const apps = outer.apps
                const rank = id => {
                    const i = outer.recent.indexOf(id)
                    return i < 0 ? 0 : 20 - Math.min(i, 19)
                }
                let out
                if (q === "") {
                    out = apps.slice().sort((a, b) =>
                        rank(b.app.id) - rank(a.app.id) || a.app.name.localeCompare(b.app.name))
                } else {
                    out = apps.map(e => ({ e, s: score(e.app, q) }))
                        .filter(x => x.s > 0)
                        .sort((x, y) => (y.s + rank(y.e.app.id) / 4) - (x.s + rank(x.e.app.id) / 4)
                            || x.e.app.name.localeCompare(y.e.app.name))
                        .map(x => x.e)
                }
                const rows = out.map(e => ({
                    kind: "app", app: e.app, title: e.app.name, sub: e.sub, icon: e.icon
                }))
                const result = calc(q)
                if (result !== null)
                    rows.unshift({ kind: "calc", title: "= " + result, value: result,
                                   sub: "Enter copies the result", icon: "" })
                results = rows
                selected = 0
                list.positionViewAtBeginning()
            }

            function activate(i) {
                const r = results[i]
                if (!r) return
                hide()
                if (r.kind === "calc") {
                    Quickshell.execDetached(["wl-copy", r.value])
                    return
                }
                if (r.app.runInTerminal) Quickshell.execDetached(["kitty", "-e"].concat(r.app.command))
                else r.app.execute()
                outer.launched(r.app.id)
            }

            function highlight(name, q) {
                const esc = t => t.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
                const mark = t => "<font color=\"" + Colors.primary + "\">" + esc(t) + "</font>"
                if (q === "") return esc(name)
                const i = name.toLowerCase().indexOf(q)
                if (i >= 0) return esc(name.slice(0, i)) + mark(name.slice(i, i + q.length)) + esc(name.slice(i + q.length))
                let out = "", j = 0
                for (const c of name) {
                    if (j < q.length && c.toLowerCase() === q[j]) { out += mark(c); j++ }
                    else out += esc(c)
                }
                return j === q.length ? out : esc(name)
            }

            function move(delta) {
                if (results.length === 0) return
                selected = Math.max(0, Math.min(results.length - 1, selected + delta))
                list.positionViewAtIndex(selected, ListView.Contain)
            }

            Rectangle {
                id: panel
                width: parent.width
                height: field.height + root.maxRows * root.rowH + 3 * root.pad
                radius: Style.radiusM
                color: Style.glass(Colors.surfaceContainer, 0.9)
                border.color: Colors.outlineVariant
                border.width: 1

                Item {
                    id: field
                    x: root.pad + 8; y: root.pad
                    width: parent.width - 2 * root.pad - 16
                    height: 44

                    Text {
                        id: glyph
                        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                        text: "\uf002"
                        font.family: Style.iconFont
                        width: 28
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: 16
                        color: Colors.primary
                    }

                    TextInput {
                        id: input
                        anchors {
                            left: glyph.right; leftMargin: 12; right: counter.left; rightMargin: 12
                            verticalCenter: parent.verticalCenter
                        }
                        focus: true
                        font.family: Style.textFont
                        font.pixelSize: 19
                        color: Colors.onSurface
                        selectionColor: Qt.alpha(Colors.primary, 0.4)
                        clip: true
                        onTextChanged: root.refresh()

                        Keys.onPressed: event => {
                            const ctrl = event.modifiers & Qt.ControlModifier
                            if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab
                                    || (ctrl && event.key === Qt.Key_N)) root.move(1)
                            else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab
                                    || (ctrl && event.key === Qt.Key_P)) root.move(-1)
                            else if (event.key === Qt.Key_PageDown) root.move(root.maxRows)
                            else if (event.key === Qt.Key_PageUp) root.move(-root.maxRows)
                            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.activate(root.selected)
                            else if (event.key === Qt.Key_Escape) root.hide()
                            else return
                            event.accepted = true
                        }

                        Text {
                            visible: input.text === ""
                            text: "Search apps, or type a sum"
                            font: input.font
                            color: Colors.outline
                        }
                    }

                    Text {
                        id: counter
                        anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                        text: root.results.length
                        font.family: Style.textFont
                        font.pixelSize: Style.body
                        color: Colors.outline
                    }
                }

                ListView {
                    id: list
                    x: root.pad
                    y: field.y + field.height + root.pad
                    width: parent.width - 2 * root.pad
                    height: root.maxRows * root.rowH
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: root.results

                    ScrollBar.vertical: ScrollBar {
                        id: scrollBar
                        visible: list.contentHeight > list.height
                        policy: ScrollBar.AlwaysOn
                        padding: 0
                        contentItem: Rectangle {
                            implicitWidth: 4
                            radius: 2
                            color: scrollBar.pressed ? Colors.primary : Colors.outline
                        }
                        background: Item {}
                    }

                    delegate: Rectangle {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property bool sel: index === root.selected

                        width: list.width - (scrollBar.visible ? 10 : 0)
                        height: root.rowH
                        radius: Style.radiusS
                        color: sel ? Colors.primaryContainer : "transparent"

                        IconImage {
                            id: icon
                            visible: row.modelData.kind === "app"
                            anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                            implicitSize: 28
                            source: visible ? outer.appIcon(row.modelData.icon) : ""
                        }

                        Text {
                            id: title
                            anchors {
                                left: parent.left; leftMargin: 48; right: hint.left; rightMargin: 12
                                verticalCenter: parent.verticalCenter
                            }
                            textFormat: row.modelData.kind === "calc" ? Text.PlainText : Text.StyledText
                            text: row.modelData.kind === "calc" ? row.modelData.title
                                : root.highlight(row.modelData.title, root.query)
                            elide: Text.ElideRight
                            font.family: Style.textFont
                            font.pixelSize: 15
                            font.weight: row.modelData.kind === "calc" ? Font.DemiBold : Font.Normal
                            color: row.sel ? Colors.onPrimaryContainer : Colors.onSurface
                        }

                        Text {
                            id: hint
                            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                            width: Math.min(implicitWidth, Math.max(140, row.width - 72 - title.implicitWidth))
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            text: row.modelData.sub
                            font.family: Style.textFont
                            font.pixelSize: Style.footnote
                            color: row.sel ? Colors.onPrimaryContainer : Colors.onSurfaceVariant
                        }

                        HoverSelect {
                            anchors.fill: parent
                            onMoved: root.selected = row.index
                            onClicked: root.activate(row.index)
                        }
                    }
                }

                SWheel { flick: list }
            }
        }
    }
}
