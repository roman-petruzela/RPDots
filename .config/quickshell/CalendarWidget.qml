import QtQuick
import "Colors.js" as Colors
import "settings"
import qs

Column {
    id: cal
    spacing: 8

    property int cell: 34
    property int viewYear: new Date().getFullYear()
    property int viewMonth: new Date().getMonth()
    readonly property bool onThisMonth: {
        const d = new Date()
        return viewYear === d.getFullYear() && viewMonth === d.getMonth()
    }
    width: 7 * cell

    ListModel { id: days }

    function build() {
        days.clear()
        const lead = (new Date(viewYear, viewMonth, 1).getDay() + 6) % 7
        const today = new Date().toDateString()
        for (let i = 0; i < 42; i++) {
            const d = new Date(viewYear, viewMonth, 1 - lead + i)
            days.append({ d: d.getDate(), cur: d.getMonth() === viewMonth,
                          now: d.toDateString() === today, weekend: i % 7 > 4 })
        }
    }
    function shift(n) {
        const d = new Date(viewYear, viewMonth + n, 1)
        viewYear = d.getFullYear()
        viewMonth = d.getMonth()
        build()
    }
    function reset() {
        viewYear = new Date().getFullYear()
        viewMonth = new Date().getMonth()
        build()
    }

    Component.onCompleted: build()

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        property real accum: 0
        onWheel: e => {
            accum += e.angleDelta.y
            while (Math.abs(accum) >= 120) {
                cal.shift(accum > 0 ? -1 : 1)
                accum -= accum > 0 ? 120 : -120
            }
        }
    }

    Item {
        width: parent.width
        height: 34

        Text {
            x: 8
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.locale("en_US").standaloneMonthName(cal.viewMonth) + " " + cal.viewYear
            font.family: Style.textFont
            font.pixelSize: Style.callout
            font.weight: Font.DemiBold
            color: Colors.onSurface
        }
        Row {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 4
            SButton { visible: !cal.onThisMonth; flat: true; text: "Today"; onClicked: cal.reset() }
            SButton { flat: true; icon: "\u{f0141}"; label: "Previous month"; onClicked: cal.shift(-1) }
            SButton { flat: true; icon: "\u{f0142}"; label: "Next month"; onClicked: cal.shift(1) }
        }
    }

    Row {
        Repeater {
            model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
            Text {
                required property string modelData
                required property int index
                width: cal.cell
                text: modelData
                horizontalAlignment: Text.AlignHCenter
                font.family: Style.textFont
                font.pixelSize: Style.caption
                font.weight: Font.DemiBold
                color: index > 4 ? Colors.primary : Colors.onSurfaceVariant
            }
        }
    }

    Grid {
        columns: 7
        Repeater {
            model: days
            Item {
                width: cal.cell
                height: cal.cell - 2

                Rectangle {
                    anchors.centerIn: parent
                    width: parent.height; height: width; radius: width / 2
                    color: model.now ? Colors.primary : "transparent"
                }
                Text {
                    anchors.centerIn: parent
                    text: model.d
                    font.family: Style.textFont
                    font.pixelSize: Style.body
                    font.weight: model.now ? Font.Bold : Font.Normal
                    color: model.now ? Colors.onPrimary
                        : !model.cur ? Qt.alpha(Colors.onSurfaceVariant, 0.45)
                        : model.weekend ? Colors.primary : Colors.onSurface
                }
            }
        }
    }
}
