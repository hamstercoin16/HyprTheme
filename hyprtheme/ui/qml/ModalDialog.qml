import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

// Centered glass dialog with optional text input.
Popup {
    id: d
    property string title: ""
    property string message: ""
    property bool withInput: false
    property string inputValue: ""
    property string placeholder: ""
    property string okText: "OK"
    property bool danger: false
    signal accepted(string value)

    parent: Overlay.overlay
    anchors.centerIn: parent
    width: Math.min(460, parent ? parent.width - 40 : 460)
    modal: true
    focus: true
    padding: 24
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    onOpened: if (withInput) { input.text = inputValue; input.selectAll(); input.forceActiveFocus() }

    function accept() { d.accepted(withInput ? input.text : ""); d.close() }

    Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.55) }
    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 160 }
        NumberAnimation { property: "scale"; from: 0.94; to: 1; duration: 220; easing.type: Easing.OutBack }
    }
    exit: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 120 } }

    background: Rectangle {
        radius: 22
        color: "#161823"
        border.color: Style.strokeHi
    }

    contentItem: ColumnLayout {
        spacing: 16
        Text { text: d.title; color: Style.text; font.pixelSize: 18; font.weight: Font.DemiBold }
        Text {
            visible: d.message !== ""
            text: d.message; color: Style.sub; font.pixelSize: 13
            wrapMode: Text.WordWrap; Layout.fillWidth: true
        }
        Field {
            id: input
            visible: d.withInput
            Layout.fillWidth: true
            placeholderText: d.placeholder
            Keys.onReturnPressed: d.accept()
            Keys.onEnterPressed: d.accept()
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Item { Layout.fillWidth: true }
            AppButton { text: L.t("Cancel", "Отмена"); onClicked: d.close() }
            AppButton { text: d.okText; kind: d.danger ? "danger" : "primary"; onClicked: d.accept() }
        }
    }
}
