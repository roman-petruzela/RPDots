import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import "Colors.js" as Colors
import "settings"
import qs

PanelWindow {
    id: root

    readonly property string home: Quickshell.env("HOME")
    property var entries: []
    property string filter: ""
    property bool applying: false
    property bool videoAllowed: true
    property int settledIndex: -1
    property int thumbEpoch: 0
    property string listSig: ""
    property string currentPath: ""
    property bool wallpaperShown: false
    property bool previewActive: false
    property url previewSource: ""
    property url previewThumb: ""
    property real fade: 0

    visible: false
    color: "transparent"

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rp-wallpaper-picker"
    WlrLayershell.keyboardFocus: root.visible
        ? WlrKeyboardFocus.Exclusive
        : WlrKeyboardFocus.None

    FocusedOutput { id: opener; window: root }

    function open() {
        applying = false
        filter = ""
        wake()
        closeAnim.stop()
        focusPath(currentPath)
        previewActive = true
        previewTimer.restart()
        lister.running = false
        lister.running = true
        inhibitCheck.running = false
        inhibitCheck.running = true
        if (visible) openAnim.restart()
        else fade = 0
        opener.show()
    }

    function close() {
        if (!visible || applying || closeAnim.running) return
        openAnim.stop()
        closeAnim.start()
    }

    function toggle() {
        if (root.visible) root.close()
        else root.open()
    }

    onVisibleChanged: {
        if (visible) {
            openAnim.restart()
            return
        }
        applying = false
        openAnim.stop()
        closeAnim.stop()
        settledIndex = -1
        previewActive = false
    }

    NumberAnimation {
        id: openAnim
        target: root; property: "fade"; from: 0; to: 1
        duration: Style.normal; easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: closeAnim
        target: root; property: "fade"; to: 0
        duration: Style.fast; easing.type: Easing.InQuad
        onFinished: root.visible = false
    }

    Process {
        id: lister
        command: [root.home + "/.local/bin/pick-wallpaper.sh", "--list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const list = []
                for (const line of text.split("\n")) {
                    const f = line.split("\t")
                    if (f.length < 4) continue
                    const name = root.prettyName(f[0])
                    list.push({
                        path: f[0],
                        thumb: f[1],
                        video: f[2] === "video",
                        current: f[3] === "1",
                        name: name,
                        search: (name + " " + f[0].split("/").pop()).toLowerCase()
                    })
                }
                const cur = list.find(e => e.current)
                const curPath = cur ? cur.path : ""
                const sig = list.map(e => e.path + "\t" + e.thumb).join("\n")
                root.entries = list
                if (sig !== root.listSig) {
                    root.listSig = sig
                    root.currentPath = curPath
                    root.rebuild(curPath)
                } else if (curPath !== root.currentPath) {
                    root.markCurrent(curPath)
                    root.focusPath(curPath)
                }
                shownSignal.path = ""
                shownSignal.path = root.shownFile
            }
        }
    }

    Process {
        id: inhibitCheck
        command: ["test", "-e", root.home + "/.cache/niri-rice/video-inhibit"]
        onExited: code => root.videoAllowed = code !== 0
    }

    ListModel { id: shown }

    function focusPath(path) {
        for (let i = 0; i < shown.count; i++) {
            if (shown.get(i).path !== path) continue
            view.jump(i)
            return
        }
    }

    function markCurrent(path) {
        currentPath = path
        for (const e of entries) e.current = e.path === path
        for (let i = 0; i < shown.count; i++)
            shown.setProperty(i, "current", shown.get(i).path === path)
    }

    function rebuild(focusPath) {
        const q = filter.trim().toLowerCase()
        rebuilding = true
        shown.clear()
        let focus = 0
        for (const e of entries) {
            if (q !== "" && !e.search.includes(q)) continue
            if (e.path === focusPath) focus = shown.count
            shown.append(e)
        }
        view.jump(Math.min(focus, shown.count - 1))
        rebuilding = false
        updatePreviewThumb()
        settleTimer.restart()
        previewTimer.restart()
    }

    onFilterChanged: {
        const cur = currentEntry()
        rebuild(cur ? cur.path : "")
    }

    function currentEntry() {
        return shown.count > 0 && view.currentIndex >= 0 ? shown.get(view.currentIndex) : null
    }

    function prettyName(path) {
        const file = path.split("/").pop()
        let n = file.replace(/\.[^.]+$/, "")
            .replace(/[-_.]?moewalls[-_.]com$/i, "")
            .replace(/[-_.]\d{3,5}x\d{3,5}([-_.]\d+)?$/i, "")
            .replace(/[-_]\d{6,}$/, "")
            .replace(/[-_.]+/g, " ")
            .trim()
        return n ? n.charAt(0).toUpperCase() + n.slice(1) : file
    }

    property bool idle: false
    property bool rebuilding: false
    function wake() {
        idle = false
        idleTimer.restart()
    }
    Timer { id: idleTimer; interval: 2000; running: root.visible; onTriggered: root.idle = true }

    function step(delta) {
        if (shown.count === 0) return
        wake()
        view.currentIndex = ((view.currentIndex + delta) % shown.count + shown.count) % shown.count
    }

    function shuffle() {
        if (shown.count > 1) step(1 + Math.floor(Math.random() * (shown.count - 1)))
    }

    function entryAt(offset) {
        if (shown.count === 0 || view.currentIndex < 0) return null
        return shown.get(((view.currentIndex + offset) % shown.count + shown.count) % shown.count)
    }
    function fullSource(e) { return e && !e.video ? "file://" + e.path : "" }

    readonly property string shownFile: home + "/.cache/niri-rice/wallpaper-shown"

    function apply() {
        const e = currentEntry()
        if (!e || applying) return
        applying = true
        wallpaperShown = false
        markCurrent(e.path)
        Quickshell.execDetached(["env", "AWWW_TRANSITION_TYPE=none", "WALL_TRANSITION_TYPE=none",
                                 root.home + "/.local/bin/apply-wallpaper-theme.sh", e.path])
        revealTimeout.restart()
    }

    function maybeReveal() {
        if (!applying || !wallpaperShown) return
        revealTimeout.stop()
        previewActive = false
        closeAnim.start()
    }

    FileView {
        id: shownSignal
        watchChanges: true
        onFileChanged: {
            if (!root.applying) return
            root.wallpaperShown = true
            root.maybeReveal()
        }
    }

    Timer {
        id: revealTimeout
        interval: 2500
        onTriggered: {
            root.wallpaperShown = true
            root.maybeReveal()
        }
    }

    Timer {
        id: settleTimer
        interval: 450
        onTriggered: root.settledIndex = view.currentIndex
    }

    Timer {
        interval: 1500
        repeat: true
        running: root.visible
        onTriggered: root.thumbEpoch++
    }

    Timer {
        id: previewTimer
        interval: 110
        onTriggered: {
            const e = root.currentEntry()
            if (e) root.previewSource = "file://" + (e.video ? e.thumb : e.path)
        }
    }

    function updatePreviewThumb() {
        const e = currentEntry()
        if (e) previewThumb = "file://" + e.thumb
    }

    Item {
        id: stage
        anchors.fill: parent
        focus: root.visible
        opacity: root.fade

        Keys.onPressed: event => {
            if (root.applying) { event.accepted = true; return }
            root.wake()
            const ctrl = event.modifiers & Qt.ControlModifier
            switch (event.key) {
            case Qt.Key_Left:
            case Qt.Key_Up:       root.step(-1); break
            case Qt.Key_Right:
            case Qt.Key_Down:     root.step(1); break
            case Qt.Key_PageUp:   root.step(-5); break
            case Qt.Key_PageDown: root.step(5); break
            case Qt.Key_Home:     view.currentIndex = 0; break
            case Qt.Key_End:      view.currentIndex = shown.count - 1; break
            case Qt.Key_Return:
            case Qt.Key_Enter:    root.apply(); break
            case Qt.Key_Escape:
                if (root.filter !== "") root.filter = ""
                else root.close()
                break
            case Qt.Key_Backspace:
                root.filter = ctrl ? "" : root.filter.slice(0, -1)
                break
            default:
                if (ctrl && event.key === Qt.Key_R) root.shuffle()
                else if (!ctrl && event.text.length === 1 && event.text >= " ") root.filter += event.text
                else return
            }
            event.accepted = true
        }

        Rectangle { anchors.fill: parent; color: Colors.background }

        // The thumbnail shows at once; the full image covers it as soon as it is decoded.
        Image {
            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            source: root.visible && root.currentEntry() ? "file://" + root.currentEntry().thumb : ""
        }
        Image {
            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize: Qt.size(stage.width, stage.height)
            visible: status === Image.Ready
            source: root.visible ? root.fullSource(root.currentEntry()) : ""
        }
        Repeater {
            model: [-2, -1, 1, 2]
            Image {
                required property int modelData
                visible: false
                asynchronous: true
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(stage.width, stage.height)
                source: root.visible && !root.rebuilding ? root.fullSource(root.entryAt(modelData)) : ""
            }
        }

        Loader {
            anchors.fill: parent
            active: root.visible && root.videoAllowed && !root.applying
                && root.settledIndex === view.currentIndex && (root.currentEntry()?.video ?? false)
            source: "WallpaperVideoPreview.qml"
            onLoaded: item.path = root.currentEntry().path
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onPositionChanged: root.wake()
            property real wheelAccum: 0
            onWheel: wheel => {
                wheelAccum += wheel.angleDelta.y + wheel.angleDelta.x
                while (Math.abs(wheelAccum) >= 120) {
                    root.step(wheelAccum > 0 ? -1 : 1)
                    wheelAccum -= wheelAccum > 0 ? 120 : -120
                }
            }
        }

        Item {
            id: chrome
            anchors.fill: parent
            opacity: root.applying ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: Style.fast } }

            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: parent.height * 0.4
                opacity: root.idle ? 0.5 : 1
                Behavior on opacity { NumberAnimation { duration: Style.slow } }
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 1.0; color: Qt.alpha(Colors.background, 0.85) }
                }
            }

            Column {
                anchors { left: parent.left; leftMargin: 56; right: tools.left; rightMargin: 24; bottom: view.top; bottomMargin: 8 }
                spacing: 2
                visible: shown.count > 0

                Text {
                    text: [(root.currentEntry()?.video ?? false) ? "Video" : "Image",
                           (root.currentEntry()?.current ?? false) ? "in use" : ""].filter(Boolean).join(" · ")
                    font.family: Style.textFont
                    font.pixelSize: Style.callout
                    font.weight: Font.DemiBold
                    color: Colors.primary
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: root.currentEntry()?.name ?? ""
                    font.family: Style.textFont
                    font.pixelSize: 40
                    font.weight: Font.Bold
                    color: Colors.onSurface
                }
            }

            Column {
                id: tools
                anchors { right: parent.right; rightMargin: 56; bottom: view.top; bottomMargin: 12 }
                spacing: 8

                Rectangle {
                    width: buttons.width
                    height: 34
                    radius: Style.radiusS
                    color: Style.glass(Colors.surfaceContainer, 0.85)
                    border.width: 1
                    border.color: Qt.alpha(Colors.primary, 0.45)

                    Text {
                        id: searchGlyph
                        x: 8
                        width: 20
                        anchors.verticalCenter: parent.verticalCenter
                        horizontalAlignment: Text.AlignHCenter
                        text: "\u{f0349}"
                        font.family: Style.iconFont
                        font.pixelSize: Style.callout
                        color: Colors.primary
                    }
                    Text {
                        anchors { left: searchGlyph.right; leftMargin: 8; right: counter.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        elide: Text.ElideLeft
                        text: root.filter !== "" ? root.filter + "▏" : "Type to search"
                        font.family: Style.textFont
                        font.pixelSize: Style.footnote
                        color: root.filter !== "" ? Colors.onSurface : Colors.onSurfaceVariant
                    }
                    Text {
                        id: counter
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        text: shown.count > 0 ? (view.currentIndex + 1) + " / " + shown.count : "0"
                        font.family: Style.textFont
                        font.pixelSize: Style.footnote
                        color: Colors.onSurfaceVariant
                    }
                }

                Row {
                    id: buttons
                    spacing: 8
                    SButton { glass: true; icon: "\u{f049d}"; text: "Shuffle"; onClicked: root.shuffle() }
                    SButton { glass: true; icon: "\u{f0156}"; text: "Cancel"; onClicked: root.close() }
                    SButton { icon: "\u{f012c}"; text: "Apply"; prominent: true; onClicked: root.apply() }
                }
            }

            PathView {
                id: view

                readonly property int tileW: 190
                readonly property int tileH: 128
                readonly property int slant: 34
                readonly property int slots: Math.ceil(width / tileW / 2) * 2 + 1
                readonly property int used: Math.max(1, Math.min(shown.count, slots))

                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: 24 }
                height: tileH * 1.3
                opacity: root.idle ? 0.4 : 1
                Behavior on opacity { NumberAnimation { duration: Style.slow } }

                model: shown
                pathItemCount: used
                cacheItemCount: 4
                snapMode: PathView.SnapToItem
                highlightRangeMode: PathView.StrictlyEnforceRange
                preferredHighlightBegin: 0.5
                preferredHighlightEnd: 0.5
                highlightMoveDuration: Style.normal
                dragMargin: tileH / 2

                path: Path {
                    startX: (view.width - view.used * view.tileW) / 2
                    startY: view.height / 2
                    PathLine {
                        x: (view.width + view.used * view.tileW) / 2
                        y: view.height / 2
                    }
                }

                function jump(i) {
                    if (i < 0) return
                    positionViewAtIndex(i, PathView.Center)
                    currentIndex = i
                }

                onWidthChanged: jump(currentIndex)
                onMovingChanged: root.wake()
                onCurrentIndexChanged: {
                    settleTimer.restart()
                    previewTimer.restart()
                    root.updatePreviewThumb()
                }

                delegate: Item {
                    id: card

                    required property int index
                    required property string thumb
                    required property string name
                    required property bool video

                    readonly property bool focused: PathView.isCurrentItem
                    readonly property url thumbUrl: "file://" + thumb
                    readonly property real k: view.slant / view.tileH

                    width: view.tileW
                    height: view.tileH
                    z: focused ? 2 : 1
                    scale: focused ? 1.24 : 1
                    Behavior on scale { NumberAnimation { duration: Style.fast; easing.type: Easing.OutCubic } }

                    ClippingRectangle {
                        id: face
                        width: parent.width
                        height: parent.height
                        color: Colors.surfaceContainer
                        border.width: card.focused ? 3 : 1
                        border.color: card.focused ? Colors.primary : Qt.alpha(Colors.background, 0.9)
                        contentUnderBorder: true
                        layer.enabled: true
                        layer.smooth: true
                        layer.samples: 4
                        transform: Matrix4x4 {
                            matrix: Qt.matrix4x4(1, -card.k, 0, card.k * card.height / 2,
                                                 0, 1, 0, 0,
                                                 0, 0, 1, 0,
                                                 0, 0, 0, 1)
                        }

                        Item {
                            width: card.width + view.slant + 4
                            height: card.height
                            x: -view.slant / 2 - 2
                            transform: Matrix4x4 {
                                matrix: Qt.matrix4x4(1, card.k, 0, -card.k * card.height / 2,
                                                     0, 1, 0, 0,
                                                     0, 0, 1, 0,
                                                     0, 0, 0, 1)
                            }

                            Text {
                                anchors.centerIn: parent
                                width: card.width - 24
                                visible: img.status !== Image.Ready
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: card.name
                                font.family: Style.textFont
                                font.pixelSize: Style.body
                                color: Colors.onSurfaceVariant
                            }

                            Image {
                                id: img
                                anchors.fill: parent
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                sourceSize: Qt.size(448, 252)
                                source: card.thumbUrl

                                Connections {
                                    target: root
                                    function onThumbEpochChanged() {
                                        if (img.status === Image.Error) {
                                            img.source = ""
                                            img.source = card.thumbUrl
                                        }
                                    }
                                }
                            }

                            Text {
                                visible: card.video
                                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 6 }
                                text: "\u{f040a}"
                                font.family: Style.iconFont
                                font.pixelSize: 18
                                style: Text.Outline
                                styleColor: Colors.background
                                color: Colors.onSurface
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.wake()
                            if (card.focused) root.apply()
                            else view.currentIndex = card.index
                        }
                    }
                }
            }
        }

        Text {
            anchors.centerIn: parent
            visible: shown.count === 0 && !lister.running
            horizontalAlignment: Text.AlignHCenter
            text: root.filter !== ""
                ? "No wallpaper matches “" + root.filter + "”.\nBackspace edits the search, Esc clears it."
                : "No wallpapers found.\nAdd images or videos to ~/Pictures/Wallpapers."
            font.family: Style.textFont
            font.pixelSize: 16
            lineHeight: 1.3
            color: Colors.onSurface
        }
    }
}
