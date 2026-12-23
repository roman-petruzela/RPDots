import QtQuick

Item {
    id: watcher
    required property Flickable flick
    readonly property Item focused: Window.activeFocusItem

    onFocusedChanged: {
        let p = focused
        while (p && p !== flick.contentItem) p = p.parent
        if (!p) return
        const y = focused.mapToItem(flick.contentItem, 0, 0).y
        const max = Math.max(0, flick.contentHeight - flick.height)
        if (y < flick.contentY) flick.contentY = Math.max(0, y - 8)
        else if (y + focused.height > flick.contentY + flick.height)
            flick.contentY = Math.min(max, y + focused.height - flick.height + 8)
    }
}
