import QtQuick
import QtQuick.Layouts

// Frosted card: translucent fill, hairline border, soft top highlight.
Rectangle {
    id: card
    property string title: ""
    property string subtitle: ""
    default property alias content: body.data
    property alias headerRight: headerSlot.data
    property int padding: 20

    radius: Style.radius
    color: Style.glass
    border.color: Style.stroke
    border.width: 1
    implicitHeight: col.implicitHeight + padding * 2
    Layout.fillWidth: true

    Rectangle { // top sheen
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 1 }
        height: parent.height / 2
        radius: parent.radius
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.05) }
            GradientStop { position: 1; color: "transparent" }
        }
    }

    ColumnLayout {
        id: col
        anchors { fill: parent; margins: card.padding }
        spacing: 14
        RowLayout {
            visible: card.title !== ""
            Layout.fillWidth: true
            ColumnLayout {
                spacing: 2
                Layout.fillWidth: true
                Text { text: card.title; color: Style.text; font.pixelSize: 16; font.weight: Font.DemiBold }
                Text {
                    visible: card.subtitle !== ""
                    text: card.subtitle; color: Style.sub; font.pixelSize: 12
                    wrapMode: Text.WordWrap; Layout.fillWidth: true
                }
            }
            Row { id: headerSlot; spacing: 8 }
        }
        ColumnLayout { id: body; spacing: 14; Layout.fillWidth: true }
    }
}
