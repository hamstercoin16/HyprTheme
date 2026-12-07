import QtQuick
import QtQuick.Controls.Basic

// Styled single-line text input. Bind `value` (not `text`): typing would
// break a `text` binding. `committed(text)` fires on Enter / focus loss, after
// which the field shows `value` again (the source of truth).
TextField {
    id: f
    property string value: ""
    signal committed(string value)
    Component.onCompleted: text = value
    onValueChanged: if (!activeFocus) text = value
    onActiveFocusChanged: if (!activeFocus) Qt.callLater(function() { f.text = f.value })
    property bool valid: true
    color: Style.text
    placeholderTextColor: Style.faint
    selectionColor: Style.alpha(Style.accent, 0.5)
    selectedTextColor: Style.text
    font.pixelSize: 13
    leftPadding: 12
    rightPadding: 12
    implicitHeight: 38
    background: Rectangle {
        radius: Style.radiusSm
        color: Qt.rgba(0, 0, 0, 0.25)
        border.width: 1
        border.color: !f.valid ? Style.danger : f.activeFocus ? Style.accent : Style.stroke
        Behavior on border.color { ColorAnimation { duration: Style.fast } }
    }
    onEditingFinished: { committed(text); Qt.callLater(function() { f.text = f.value }) }
}
