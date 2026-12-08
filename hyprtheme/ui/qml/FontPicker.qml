import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

// Searchable font list; each entry is drawn in its own face.
ColumnLayout {
    id: fp
    property var families: []
    property string current: ""
    property bool mono: false
    signal picked(string family)
    spacing: 10
    Layout.fillWidth: true

    property string filter: ""
    readonly property var shown: {
        var f = filter.toLowerCase()
        return f ? families.filter(function(x) { return x.toLowerCase().indexOf(f) >= 0 }) : families
    }

    Field {
        Layout.fillWidth: true
        placeholderText: L.t("Search " + fp.families.length + " fonts…", "Поиск среди " + fp.families.length + " шрифтов…")
        onTextChanged: fp.filter = text
    }
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 220
        radius: Style.radiusSm
        color: Qt.rgba(0, 0, 0, 0.22)
        border.color: Style.stroke
        ListView {
            id: lv
            anchors.fill: parent
            anchors.margins: 4
            clip: true
            model: fp.shown
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}
            delegate: Rectangle {
                width: lv.width
                height: 36
                radius: 8
                readonly property bool on: modelData === fp.current
                color: on ? Style.alpha(Style.accent, 0.22) : dm.containsMouse ? Style.glassHi : "transparent"
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 12
                    width: parent.width - 40
                    elide: Text.ElideRight
                    text: modelData
                    font.family: modelData
                    font.pixelSize: 15
                    color: parent.on ? Style.text : Style.sub
                }
                Text {
                    visible: parent.on
                    anchors.right: parent.right; anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: "✓"; color: Style.accent; font.pixelSize: 15
                }
                MouseArea {
                    id: dm
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: fp.picked(modelData)
                }
            }
        }
    }
    Text {
        visible: !backend.fontInstalled(fp.current)
        text: L.t("⚠ “" + fp.current + "” is not installed; “" + backend.fontFallback(fp.current, fp.mono) + "” will be used",
                  "⚠ «" + fp.current + "» не установлен — будет использован «" + backend.fontFallback(fp.current, fp.mono) + "»")
        color: "#f5c46b"
        font.pixelSize: 12
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
    }
}
