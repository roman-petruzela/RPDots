import QtQuick
import "../Colors.js" as Colors
import qs

Item {
    id: strip

    required property var niri
    required property int workspaceId
    readonly property var workspace: { niri.revision; return niri.workspaces[workspaceId] ?? null }
    required property int screenWidth
    signal clicked()

    readonly property bool current: { niri.revision; return niri.workspaces[workspaceId]?.is_active ?? false }
    readonly property int tileHeight: current ? 16 : 8
    readonly property var layout: {
        niri.revision
        const activeId = niri.workspaces[workspaceId]?.active_window_id
        const cols = {}
        for (const w of Object.values(niri.windows)) {
            if (w.workspace_id !== workspaceId) continue
            const key = w.is_floating || !w.layout?.pos_in_scrolling_layout
                ? "float" : w.layout.pos_in_scrolling_layout[0]
            ;(cols[key] = cols[key] || []).push(w)
        }
        const keys = Object.keys(cols).filter(k => k !== "float").map(Number).sort((a, b) => a - b)
        if (cols.float) keys.push("float")
        const widths = keys.map(k => current
            ? Math.max(7, Math.round(Math.max(...cols[k].map(w => w.layout.tile_size[0])) / screenWidth * 24))
            : 3)
        const total = widths.reduce((a, b) => a + b, 0)
        const scale = Math.min(1, (current ? 140 : 24) / Math.max(1, total))
        const tiles = []
        let x = 0, focus = null
        keys.forEach((k, i) => {
            const width = Math.max(2, Math.floor(widths[i] * scale))
            const wins = current ? cols[k].slice().sort((a, b) =>
                (a.layout?.pos_in_scrolling_layout?.[1] ?? 0) - (b.layout?.pos_in_scrolling_layout?.[1] ?? 0)) : [null]
            const h = (tileHeight - 2 * (wins.length - 1)) / wins.length
            wins.forEach((w, j) => {
                const tile = { x: x, y: j * (h + 2), w: width, h: h }
                tiles.push(tile)
                if (w && w.id === activeId) focus = tile
            })
            x += width + 2
        })
        return { tiles: tiles, focus: focus, width: Math.max(0, x - 2) }
    }

    readonly property int minWidth: current ? 22 : 6
    readonly property int contentWidth: layout.tiles.length ? layout.width : minWidth
    // Even side margins, so the centered tiles don't snap half a pixel off.
    readonly property int pillWidth: Math.max(layout.width, minWidth) + 12
    width: pillWidth + (pillWidth - contentWidth) % 2

    Rectangle {
        anchors.fill: parent
        radius: Style.radiusS
        color: area.containsMouse && !strip.current ? Qt.alpha(Colors.onSurface, 0.1) : "transparent"
    }

    Item {
        anchors.centerIn: parent
        width: strip.contentWidth
        height: strip.tileHeight

        Rectangle {
            visible: strip.layout.tiles.length === 0
            anchors.fill: parent
            radius: 3
            color: "transparent"
            border.width: 1
            border.color: strip.current ? Colors.primary : Colors.outline
        }
        Repeater {
            model: strip.layout.tiles
            Rectangle {
                required property var modelData
                x: modelData.x; y: modelData.y
                width: modelData.w; height: modelData.h
                radius: Math.min(3, width / 2, height / 2)
                color: Qt.alpha(Colors.onSurfaceVariant, strip.current ? 0.45 : 0.6)
            }
        }
        Rectangle {
            visible: !!strip.layout.focus
            x: strip.layout.focus?.x ?? 0
            y: strip.layout.focus?.y ?? 0
            width: strip.layout.focus?.w ?? 0
            height: strip.layout.focus?.h ?? 0
            radius: Math.min(3, width / 2, height / 2)
            color: Colors.primary
            Behavior on x { NumberAnimation { duration: Style.normal; easing.type: Easing.OutCubic } }
            Behavior on width { NumberAnimation { duration: Style.normal; easing.type: Easing.OutCubic } }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: strip.clicked()
    }
}
