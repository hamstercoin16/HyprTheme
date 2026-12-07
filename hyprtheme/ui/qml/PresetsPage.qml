import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts

Page {
    id: page
    title: "Theme Presets"
    subtitle: "Клик по карточке загружает тему в редактор. Готовые пресеты не меняются — дублируй их, чтобы править."
    signal saveRequested()

    property string actionId: ""
    property string actionName: ""

    RowLayout {
        Layout.fillWidth: true
        spacing: 10
        AppButton { kind: "primary"; icon: "＋"; text: "Сохранить текущую как новую"; onClicked: page.saveRequested() }
        AppButton { icon: "⇣"; text: "Импорт…"; onClicked: importDialog.open() }
        Item { Layout.fillWidth: true }
    }

    component Section: Text { color: Style.sub; font.pixelSize: 13; font.weight: Font.DemiBold; topPadding: 6 }

    component ThemeCard: Rectangle {
        id: card
        required property var modelData
        readonly property var cl: modelData.colors
        readonly property bool current: modelData.id === backend.themeId
        width: 250; height: 168
        radius: 18
        color: cl.background
        border.width: current ? 2 : 1
        border.color: current ? cl.accent : cm.containsMouse ? Style.strokeHi : Style.stroke
        scale: cm.pressed ? 0.98 : 1
        Behavior on scale { NumberAnimation { duration: 90 } }

        // mini window mock
        Rectangle {
            x: 14; y: 14; width: parent.width - 28; height: 70
            radius: 10
            color: card.cl.surface
            border.width: 2
            border.color: card.cl.border_active
            Rectangle { x: 10; y: 12; width: 60; height: 8; radius: 4; color: card.cl.accent }
            Rectangle { x: 10; y: 28; width: 120; height: 6; radius: 3; color: card.cl.text; opacity: 0.6 }
            Rectangle { x: 10; y: 42; width: 90; height: 6; radius: 3; color: card.cl.subtext; opacity: 0.5 }
            Rectangle { anchors.right: parent.right; anchors.rightMargin: 10; y: 12; width: 34; height: 18; radius: 9; color: card.cl.accent2 }
        }
        Row {
            x: 14; y: 94
            spacing: 5
            Repeater {
                model: ["accent", "accent2", "success", "warning", "urgent", "text"]
                Rectangle { width: 22; height: 12; radius: 6; color: card.cl[modelData] }
            }
        }
        Text {
            x: 14; y: 118
            width: parent.width - 28
            text: card.modelData.name
            color: card.cl.text
            font.pixelSize: 15
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Text {
            x: 14; y: 140
            text: card.current ? "● в редакторе" : card.modelData.builtin ? "пресет" : "моя тема"
            color: card.current ? card.cl.accent : card.cl.subtext
            font.pixelSize: 11
        }

        MouseArea {
            id: cm
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: backend.loadTheme(card.modelData.id)
        }
        Row { // hover actions
            anchors.right: parent.right; anchors.rightMargin: 10
            anchors.bottom: parent.bottom; anchors.bottomMargin: 10
            spacing: 4
            id: acts
            opacity: cm.containsMouse || hovered ? 1 : 0
            readonly property bool hovered: a1.hovered || a2.hovered || a3.hovered || a4.hovered
            Behavior on opacity { NumberAnimation { duration: 120 } }
            CardAction { id: a1; glyph: "⧉"; tip: "Дублировать"; onHit: backend.duplicateTheme(card.modelData.id) }
            CardAction { id: a2; glyph: "✎"; tip: "Переименовать"; visible: !card.modelData.builtin
                  onHit: { page.actionId = card.modelData.id; page.actionName = card.modelData.name; renameDialog.open() } }
            CardAction { id: a3; glyph: "⇡"; tip: "Экспорт"; onHit: { page.actionId = card.modelData.id; exportDialog.open() } }
            CardAction { id: a4; glyph: "🗑"; tip: "Удалить"; visible: !card.modelData.builtin
                  onHit: { page.actionId = card.modelData.id; page.actionName = card.modelData.name; deleteDialog.open() } }
        }
    }

    Section { text: "Мои темы" }
    Text {
        visible: backend.themes.filter(function(t) { return !t.builtin }).length === 0
        text: "Пока пусто. Настрой оформление и нажми «Сохранить» — тема получит имя «Тема 1», «Тема 2»… или своё."
        color: Style.faint; font.pixelSize: 13
        wrapMode: Text.WordWrap; Layout.fillWidth: true
    }
    Flow {
        Layout.fillWidth: true
        spacing: 14
        Repeater { model: backend.themes.filter(function(t) { return !t.builtin }); delegate: ThemeCard {} }
    }
    Section { text: "Готовые пресеты" }
    Flow {
        Layout.fillWidth: true
        spacing: 14
        Repeater { model: backend.themes.filter(function(t) { return t.builtin }); delegate: ThemeCard {} }
    }

    ModalDialog {
        id: renameDialog
        title: "Переименовать тему"
        withInput: true
        inputValue: page.actionName
        okText: "Переименовать"
        onAccepted: (v) => { if (v.trim()) backend.renameTheme(page.actionId, v) }
    }
    ModalDialog {
        id: deleteDialog
        title: "Удалить «" + page.actionName + "»?"
        message: "Файл темы будет удалён. Конфиги системы это не затрагивает."
        okText: "Удалить"
        danger: true
        onAccepted: backend.deleteTheme(page.actionId)
    }
    FileDialog {
        id: exportDialog
        title: "Экспорт темы"
        fileMode: FileDialog.SaveFile
        defaultSuffix: "json"
        nameFilters: ["HyprTheme (*.json)"]
        onAccepted: backend.exportTheme(page.actionId, selectedFile)
    }
    FileDialog {
        id: importDialog
        title: "Импорт темы"
        nameFilters: ["HyprTheme (*.json)"]
        onAccepted: backend.importTheme(selectedFile)
    }
}
