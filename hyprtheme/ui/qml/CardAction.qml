import QtQuick

// Round icon button shown on theme cards on hover.
Rectangle {
    id: act
    property string glyph
    property string tip
    property bool hovered: am.containsMouse
    signal hit()
    width: 28; height: 28; radius: 14
    color: am.containsMouse ? Qt.rgba(1, 1, 1, 0.25) : Qt.rgba(0, 0, 0, 0.35)
    Text { anchors.centerIn: parent; text: act.glyph; color: "white"; font.pixelSize: 13 }
    MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: act.hit() }
    Tip { text: act.tip; show: am.containsMouse }
}
