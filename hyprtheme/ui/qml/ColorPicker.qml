import QtQuick
import QtQuick.Layouts

// HSV square + hue strip + HEX / RGB / HSL inputs.
// Set `value` ("#rrggbb"); listen to picked(hex).
ColumnLayout {
    id: p
    property string value: "#89b4fa"
    signal picked(string hex)
    spacing: 12

    // Internal HSV state, kept so hue survives grey colors.
    property real hue: 0
    property real sat: 0
    property real val: 0
    property bool _sync: false

    function fromValue() {
        var c = Qt.color(value)
        _sync = true
        if (c.hsvHue >= 0) hue = c.hsvHue
        sat = c.hsvSaturation
        val = c.hsvValue
        _sync = false
    }
    onValueChanged: fromValue()
    Component.onCompleted: fromValue()

    function hex(c) { return String(c).toLowerCase().slice(0, 7) }
    function emitHsv() { if (!_sync) p.picked(hex(Qt.hsva(hue, sat, val, 1))) }

    RowLayout {
        Layout.fillWidth: true
        spacing: 12
        // Saturation / value square
        Rectangle {
            id: sq
            Layout.fillWidth: true
            Layout.preferredHeight: 170
            radius: 12
            clip: true
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#ffffff" }
                GradientStop { position: 1; color: Qt.hsva(p.hue, 1, 1, 1) }
            }
            Rectangle {
                anchors.fill: parent
                radius: 12
                gradient: Gradient {
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 1; color: "#000000" }
                }
            }
            Rectangle {
                width: 18; height: 18; radius: 9
                x: p.sat * sq.width - 9
                y: (1 - p.val) * sq.height - 9
                color: p.value
                border.width: 3
                border.color: "white"
            }
            MouseArea {
                anchors.fill: parent
                preventStealing: true
                cursorShape: Qt.CrossCursor
                function set(m) {
                    p.sat = Math.max(0, Math.min(1, m.x / width))
                    p.val = Math.max(0, Math.min(1, 1 - m.y / height))
                    p.emitHsv()
                }
                onPressed: (m) => set(m)
                onPositionChanged: (m) => { if (pressed) set(m) }
            }
        }
        // Hue strip
        Rectangle {
            id: hueBar
            Layout.preferredWidth: 22
            Layout.preferredHeight: 170
            radius: 11
            gradient: Gradient {
                GradientStop { position: 0.000; color: "#ff0000" }
                GradientStop { position: 0.167; color: "#ffff00" }
                GradientStop { position: 0.333; color: "#00ff00" }
                GradientStop { position: 0.500; color: "#00ffff" }
                GradientStop { position: 0.667; color: "#0000ff" }
                GradientStop { position: 0.833; color: "#ff00ff" }
                GradientStop { position: 1.000; color: "#ff0000" }
            }
            Rectangle {
                width: 28; height: 10; radius: 5
                x: -3
                y: p.hue * hueBar.height - 5
                color: "transparent"
                border.width: 3; border.color: "white"
            }
            MouseArea {
                anchors.fill: parent
                anchors.margins: -4
                preventStealing: true
                cursorShape: Qt.PointingHandCursor
                function set(m) { p.hue = Math.max(0, Math.min(0.999, m.y / hueBar.height)); p.emitHsv() }
                onPressed: (m) => set(m)
                onPositionChanged: (m) => { if (pressed) set(m) }
            }
        }
    }

    // Numeric inputs
    GridLayout {
        Layout.fillWidth: true
        columns: 4
        columnSpacing: 8
        rowSpacing: 8
        readonly property var info: backend.colorInfo(p.value)

        Text { text: "HEX"; color: Style.sub; font.pixelSize: 12 }
        Field {
            Layout.columnSpan: 3
            Layout.fillWidth: true
            value: p.value
            font.family: "monospace"
            valid: backend.isColor(text)
            onCommitted: (v) => { if (backend.isColor(v)) p.picked(backend.colorInfo(v).hex) }
        }

        Text { text: "RGB"; color: Style.sub; font.pixelSize: 12 }
        Repeater {
            model: ["r", "g", "b"]
            Field {
                Layout.fillWidth: true
                value: parent.info[modelData] !== undefined ? parent.info[modelData] : ""
                inputMethodHints: Qt.ImhDigitsOnly
                validator: IntValidator { bottom: 0; top: 255 }
                onCommitted: (v) => {
                    var i = parent.info
                    var r = modelData === "r" ? +v : i.r, g = modelData === "g" ? +v : i.g, b = modelData === "b" ? +v : i.b
                    p.picked(backend.fromRgb(r, g, b))
                }
            }
        }

        Text { text: "HSL"; color: Style.sub; font.pixelSize: 12 }
        Repeater {
            model: ["h", "s", "l"]
            Field {
                Layout.fillWidth: true
                value: parent.info[modelData] !== undefined ? parent.info[modelData] : ""
                validator: IntValidator { bottom: 0; top: 360 }
                onCommitted: (v) => {
                    var i = parent.info
                    var h = modelData === "h" ? +v : i.h, s = modelData === "s" ? +v : i.s, l = modelData === "l" ? +v : i.l
                    p.picked(backend.fromHsl(h, s, l))
                }
            }
        }
    }
}
