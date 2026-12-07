import QtQuick
import QtQuick.Layouts

// Large animated toggle with a label and an optional description.
Item {
    id: s
    property bool checked: false
    property string label: ""
    property string description: ""
    property bool compact: false
    signal toggled(bool value)

    Layout.fillWidth: !compact
    implicitHeight: Math.max(track.height, textCol.implicitHeight)
    implicitWidth: compact ? track.width + (label ? lbl.implicitWidth + 10 : 0) : 300

    ColumnLayout {
        id: textCol
        visible: s.label !== ""
        anchors.left: s.compact ? track.right : parent.left
        anchors.leftMargin: s.compact ? 10 : 0
        anchors.right: s.compact ? undefined : track.left
        anchors.rightMargin: 16
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        Text { id: lbl; text: s.label; color: Style.text; font.pixelSize: 14 }
        Text {
            visible: s.description !== "" && !s.compact
            text: s.description; color: Style.sub; font.pixelSize: 12
            wrapMode: Text.WordWrap; Layout.fillWidth: true
        }
    }

    Rectangle {
        id: track
        anchors.right: s.compact ? undefined : parent.right
        anchors.left: s.compact ? parent.left : undefined
        anchors.verticalCenter: parent.verticalCenter
        width: s.compact ? 46 : 58
        height: s.compact ? 26 : 32
        radius: height / 2
        color: s.checked ? Style.accent : Qt.rgba(1, 1, 1, 0.10)
        border.color: s.checked ? "transparent" : Style.stroke
        Behavior on color { ColorAnimation { duration: Style.med } }

        Rectangle {
            id: knob
            width: track.height - 6
            height: width
            radius: width / 2
            y: 3
            x: s.checked ? track.width - width - 3 : 3
            color: s.checked ? Style.textOn(Style.accent) : "#d7d9e2"
            Behavior on x { NumberAnimation { duration: Style.med; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
            scale: ma.pressed ? 0.88 : 1
            Behavior on scale { NumberAnimation { duration: 100 } }
        }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: s.toggled(!s.checked)
    }
}
