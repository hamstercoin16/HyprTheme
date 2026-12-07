import QtQuick
import QtQuick.Layouts

// Preview header + the mock desktop.
ColumnLayout {
    spacing: 12

    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        ColumnLayout {
            spacing: 0
            Layout.fillWidth: true
            Text { text: "Live Preview"; color: Style.text; font.pixelSize: 16; font.weight: Font.DemiBold }
            Text {
                text: backend.liveMode ? "● Live: рабочий стол тоже обновляется" : "Мгновенный просмотр, система не меняется"
                color: backend.liveMode ? Style.ok : Style.faint
                font.pixelSize: 11
            }
        }
        BigSwitch { compact: true; label: "Меню"; checked: preview.showMenu; onToggled: (v) => preview.showMenu = v }
    }

    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Rectangle { // 16:10 "monitor"
            readonly property real ratio: 1.6
            width: Math.min(parent.width, parent.height * ratio)
            height: width / ratio
            anchors.horizontalCenter: parent.horizontalCenter
            radius: 16
            color: "black"
            clip: true
            LivePreview {
                id: preview
                anchors.fill: parent
            }
        }
    }

    // applied-vs-draft hint
    Text {
        Layout.fillWidth: true
        visible: backend.dirty
        text: "Изменения пока только в редакторе. «Применить» запишет их в конфиги (с резервной копией)."
        color: Style.sub
        font.pixelSize: 11
        wrapMode: Text.WordWrap
    }
}
