import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

// Scrollable page with a title. Children go into a column of cards.
Flickable {
    id: page
    property string title: ""
    property string subtitle: ""
    default property alias content: col.data

    contentWidth: width
    contentHeight: col.implicitHeight + 120
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: ScrollBar {
        policy: ScrollBar.AsNeeded
        contentItem: Rectangle { implicitWidth: 6; radius: 3; color: Qt.rgba(1, 1, 1, 0.18) }
    }

    ColumnLayout {
        id: head
        x: 4; y: 4
        width: page.width - 16
        spacing: 4
        Text { text: page.title; color: Style.text; font.pixelSize: 26; font.weight: Font.Bold }
        Text { text: page.subtitle; color: Style.sub; font.pixelSize: 13; wrapMode: Text.WordWrap; Layout.fillWidth: true }
    }
    ColumnLayout {
        id: col
        x: 4
        y: head.y + head.implicitHeight + 20
        width: page.width - 16
        spacing: Style.gap
    }
}
