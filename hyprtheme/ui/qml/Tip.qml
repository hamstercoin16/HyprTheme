import QtQuick

// Tiny tooltip shown under its parent.
Rectangle {
    property string text: ""
    property bool show: false
    visible: opacity > 0
    opacity: show ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 120 } }
    z: 1000
    anchors.top: parent.bottom
    anchors.topMargin: 6
    anchors.horizontalCenter: parent.horizontalCenter
    width: t.implicitWidth + 16
    height: t.implicitHeight + 10
    radius: 8
    color: "#1b1d27"
    border.color: Style.stroke
    Text { id: t; anchors.centerIn: parent; text: parent.text; color: Style.text; font.pixelSize: 11 }
}
