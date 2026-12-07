import QtQuick

// Clickable color chip with optional caption.
Item {
    id: sw
    property color swatch: "#888"
    property string caption: ""
    property bool selected: false
    property int size: 44
    signal clicked()

    implicitWidth: size
    implicitHeight: size + (caption ? cap.implicitHeight + 6 : 0)

    Rectangle {
        id: chip
        width: sw.size; height: sw.size
        anchors.horizontalCenter: parent.horizontalCenter
        radius: sw.size * 0.3
        color: sw.swatch
        border.width: sw.selected ? 3 : 1
        border.color: sw.selected ? "white" : Qt.rgba(1, 1, 1, 0.15)
        scale: ma.containsMouse ? 1.08 : 1
        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }
        Behavior on color { ColorAnimation { duration: 200 } }
        Rectangle { // outer ring when selected
            anchors.fill: parent
            anchors.margins: -5
            radius: parent.radius + 5
            color: "transparent"
            border.width: 2
            border.color: sw.swatch
            visible: sw.selected
        }
    }
    Text {
        id: cap
        visible: sw.caption !== ""
        anchors.top: chip.bottom
        anchors.topMargin: 6
        anchors.horizontalCenter: parent.horizontalCenter
        text: sw.caption
        color: sw.selected ? Style.text : Style.sub
        font.pixelSize: 11
        width: sw.width
        wrapMode: Text.WordWrap
        horizontalAlignment: Text.AlignHCenter
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: sw.clicked()
    }
}
