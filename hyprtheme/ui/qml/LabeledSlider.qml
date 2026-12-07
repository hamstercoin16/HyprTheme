import QtQuick
import QtQuick.Layouts

// Label + value + custom slider. Emits moved(value) while dragging.
Item {
    id: s
    property string label: ""
    property real from: 0
    property real to: 100
    property real value: 0
    property real stepSize: 1
    property int decimals: 0
    property string suffix: ""
    property bool enabledState: true
    signal moved(real value)

    Layout.fillWidth: true
    implicitHeight: 54
    opacity: enabledState ? 1 : 0.4

    readonly property real frac: (value - from) / (to - from)

    Text { text: s.label; color: Style.text; font.pixelSize: 13; anchors.left: parent.left; anchors.top: parent.top }
    Text {
        anchors.right: parent.right
        anchors.top: parent.top
        text: s.value.toFixed(s.decimals) + s.suffix
        color: Style.accent
        font.pixelSize: 13
        font.weight: Font.DemiBold
        font.family: "monospace"
    }

    Item {
        id: track
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 24
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width; height: 6; radius: 3
            color: Qt.rgba(1, 1, 1, 0.08)
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(6, parent.width * s.frac); height: 6; radius: 3
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Style.accent2 }
                GradientStop { position: 1; color: Style.accent }
            }
        }
        Rectangle {
            id: handle
            width: ma.pressed ? 22 : 18; height: width; radius: width / 2
            Behavior on width { NumberAnimation { duration: 100 } }
            anchors.verticalCenter: parent.verticalCenter
            x: (parent.width - width) * s.frac
            color: "#ffffff"
            border.width: 3
            border.color: Style.accent
        }
        MouseArea {
            id: ma
            anchors.fill: parent
            anchors.margins: -6
            enabled: s.enabledState
            cursorShape: Qt.PointingHandCursor
            preventStealing: true
            function update(mx) {
                var f = Math.max(0, Math.min(1, (mx - 6) / track.width))
                var v = s.from + f * (s.to - s.from)
                v = Math.round(v / s.stepSize) * s.stepSize
                v = Number(v.toFixed(4))
                if (v !== s.value) s.moved(v)
            }
            onPressed: (m) => update(m.x)
            onPositionChanged: (m) => { if (pressed) update(m.x) }
            onWheel: (w) => {
                var v = s.value + (w.angleDelta.y > 0 ? s.stepSize : -s.stepSize)
                v = Math.max(s.from, Math.min(s.to, Number(v.toFixed(4))))
                if (v !== s.value) s.moved(v)
            }
        }
    }
}
