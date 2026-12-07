pragma Singleton
import QtQuick

// App chrome palette. The chrome stays dark and neutral; only the accent
// follows the theme being edited, so the editor itself previews it.
QtObject {
    readonly property var t: backend.theme
    readonly property color accent: t.colors.accent
    readonly property color accent2: t.colors.accent2

    readonly property color bg: "#0a0b10"
    readonly property color glass: Qt.rgba(1, 1, 1, 0.045)
    readonly property color glassHi: Qt.rgba(1, 1, 1, 0.08)
    readonly property color stroke: Qt.rgba(1, 1, 1, 0.09)
    readonly property color strokeHi: Qt.rgba(1, 1, 1, 0.18)
    readonly property color text: "#eceef5"
    readonly property color sub: "#9a9fb2"
    readonly property color faint: "#5f6476"
    readonly property color danger: "#ff6b81"
    readonly property color ok: "#7ee0a1"

    readonly property int radius: 18
    readonly property int radiusSm: 10
    readonly property int gap: 16
    readonly property int fast: 140
    readonly property int med: 260

    function textOn(c) {
        // black or white text, whichever reads better on c
        var l = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
        return l > 0.55 ? "#111216" : "#ffffff"
    }
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }
}
