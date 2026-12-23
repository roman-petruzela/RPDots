pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    readonly property string textFont: settings["look.font"] || "Nunito"
    readonly property string font: "JetBrainsMono Nerd Font"
    readonly property string monoFont: "JetBrainsMono Nerd Font Mono"
    readonly property string iconFont: "JetBrainsMono Nerd Font Propo"
    readonly property int caption: 11
    readonly property int footnote: 12
    readonly property int body: 13
    readonly property int callout: 14

    readonly property int radiusS: 10
    readonly property int radiusM: 12
    readonly property int radiusL: 16
    readonly property int radiusXL: 22

    readonly property var settings: {
        try { return JSON.parse(cfg.text()) } catch (e) { return {} }
    }
    readonly property bool animations: String(settings["niri.animations"]) !== "false"
    readonly property bool solid: String(settings["ui.reduce_transparency"]) === "true"
    function glass(c, a) { return Qt.alpha(c, solid ? 1 : a) }
    function ms(v) { return animations ? v : 0 }
    readonly property int fast: ms(140)
    readonly property int normal: ms(220)
    readonly property int slow: ms(300)

    FileView {
        id: cfg
        path: Quickshell.env("HOME") + "/.config/niri-rice/settings.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    }
}
