import QtQuick
import QtQuick.Layouts

// Row of selectable chips. model: list of values; labels: optional display map.
ColumnLayout {
    id: c
    property string label: ""
    property var model: []
    property var labels: ({})
    property var current
    signal picked(var value)
    spacing: 8
    Layout.fillWidth: true

    Text { visible: c.label !== ""; text: c.label; color: Style.text; font.pixelSize: 13 }
    Flow {
        Layout.fillWidth: true
        spacing: 8
        Repeater {
            model: c.model
            Rectangle {
                readonly property bool on: modelData === c.current
                height: 34
                width: chipText.implicitWidth + 28
                radius: 17
                color: on ? Style.alpha(Style.accent, 0.22) : (cm.containsMouse ? Style.glassHi : Style.glass)
                border.color: on ? Style.accent : Style.stroke
                border.width: 1
                Behavior on color { ColorAnimation { duration: Style.fast } }
                Text {
                    id: chipText
                    anchors.centerIn: parent
                    text: c.labels[modelData] !== undefined ? c.labels[modelData] : String(modelData)
                    color: parent.on ? Style.text : Style.sub
                    font.pixelSize: 13
                    font.weight: parent.on ? Font.DemiBold : Font.Normal
                }
                MouseArea {
                    id: cm
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: c.picked(modelData)
                }
            }
        }
    }
}
