import QtQuick

// Pill button. kind: "primary" | "ghost" | "danger"
Rectangle {
    id: b
    property string text: ""
    property string icon: ""
    property string kind: "ghost"
    property bool enabledState: true
    property bool busy: false
    property string tip: ""
    signal clicked()

    implicitHeight: 38
    implicitWidth: row.implicitWidth + (text ? 32 : 22)
    radius: height / 2
    opacity: enabledState ? 1 : 0.4
    color: kind === "primary" ? (ma.pressed ? Qt.darker(Style.accent, 1.15) : Style.accent)
         : kind === "danger" ? Style.alpha(Style.danger, ma.containsMouse ? 0.22 : 0.12)
         : (ma.containsMouse ? Style.glassHi : Style.glass)
    border.width: kind === "primary" ? 0 : 1
    border.color: kind === "danger" ? Style.alpha(Style.danger, 0.4) : Style.stroke
    scale: ma.pressed ? 0.96 : 1
    Behavior on scale { NumberAnimation { duration: 90 } }
    Behavior on color { ColorAnimation { duration: Style.fast } }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 8
        Text {
            visible: b.icon !== "" && !b.busy
            text: b.icon
            font.pixelSize: 15
            color: lbl.color
            anchors.verticalCenter: parent.verticalCenter
        }
        Rectangle { // spinner
            visible: b.busy
            width: 14; height: 14; radius: 7
            color: "transparent"
            border.width: 2; border.color: lbl.color
            anchors.verticalCenter: parent.verticalCenter
            Rectangle { width: 6; height: 6; color: b.color; anchors.right: parent.right; anchors.top: parent.top }
            RotationAnimation on rotation { from: 0; to: 360; duration: 800; loops: Animation.Infinite; running: b.busy }
        }
        Text {
            id: lbl
            visible: b.text !== ""
            text: b.text
            font.pixelSize: 13
            font.weight: Font.DemiBold
            color: b.kind === "primary" ? Style.textOn(Style.accent) : b.kind === "danger" ? Style.danger : Style.text
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: b.enabledState ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: if (b.enabledState && !b.busy) b.clicked()
    }
    Tip { text: b.tip; show: ma.containsMouse && b.tip !== "" }
}
