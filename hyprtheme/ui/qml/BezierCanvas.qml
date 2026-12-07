import QtQuick

// Draws a cubic-bezier timing curve with a ball that runs along it.
Item {
    id: bc
    property var points: [0.25, 0.1, 0.25, 1.0]
    property color lineColor: Style.accent
    property bool selected: false
    implicitWidth: 120
    implicitHeight: 90

    onPointsChanged: cv.requestPaint()
    onLineColorChanged: cv.requestPaint()

    // y range: allow overshoot above 1 / below 0
    readonly property real yMin: Math.min(0, points[1], points[3]) - 0.05
    readonly property real yMax: Math.max(1, points[1], points[3]) + 0.05
    function px(x) { return 8 + x * (width - 16) }
    function py(y) { return height - 8 - (y - yMin) / (yMax - yMin) * (height - 16) }

    Canvas {
        id: cv
        anchors.fill: parent
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var p = bc.points
            ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.12)
            ctx.lineWidth = 1
            ctx.beginPath()
            ctx.moveTo(bc.px(0), bc.py(0)); ctx.lineTo(bc.px(1), bc.py(0))
            ctx.moveTo(bc.px(0), bc.py(1)); ctx.lineTo(bc.px(1), bc.py(1))
            ctx.stroke()
            // handles
            ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.3)
            ctx.beginPath()
            ctx.moveTo(bc.px(0), bc.py(0)); ctx.lineTo(bc.px(p[0]), bc.py(p[1]))
            ctx.moveTo(bc.px(1), bc.py(1)); ctx.lineTo(bc.px(p[2]), bc.py(p[3]))
            ctx.stroke()
            // curve
            ctx.strokeStyle = bc.lineColor
            ctx.lineWidth = 2.5
            ctx.beginPath()
            ctx.moveTo(bc.px(0), bc.py(0))
            ctx.bezierCurveTo(bc.px(p[0]), bc.py(p[1]), bc.px(p[2]), bc.py(p[3]), bc.px(1), bc.py(1))
            ctx.stroke()
        }
    }

    // ball moving with the eased progress (x = time, y = value)
    property real tt: 0
    property real vv: 0
    Rectangle {
        width: 8; height: 8; radius: 4
        color: bc.lineColor
        x: bc.px(bc.tt) - 4
        y: bc.py(bc.vv) - 4
    }
    ParallelAnimation {
        running: bc.visible && bc.selected
        loops: Animation.Infinite
        NumberAnimation { target: bc; property: "tt"; from: 0; to: 1; duration: 1200 }
        NumberAnimation {
            target: bc; property: "vv"; from: 0; to: 1; duration: 1200
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [bc.points[0], bc.points[1], bc.points[2], bc.points[3], 1, 1]
        }
    }
}
