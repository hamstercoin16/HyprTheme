import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts

Page {
    id: page
    title: L.t("Theme Presets", "Пресеты тем")
    subtitle: L.t("Clicking a card loads the theme into the editor. Built-in presets don't change; duplicate one to edit it.", "Клик по карточке загружает тему в редактор. Готовые пресеты не меняются — дублируй их, чтобы править.")
    signal saveRequested()

    property string actionId: ""
    property string actionName: ""

    RowLayout {
        Layout.fillWidth: true
        spacing: 10
        AppButton { kind: "primary"; icon: "＋"; text: L.t("Save current as new", "Сохранить текущую как новую"); onClicked: page.saveRequested() }
        AppButton { icon: "⇣"; text: L.t("Import…", "Импорт…"); onClicked: importDialog.open() }
        Item { Layout.fillWidth: true }
    }

    GlassCard {
        title: L.t("Scheme code", "Код схемы")
        subtitle: L.t("Everything in one line: colours, terminal palette, fonts, appearance, animations, wallpaper, GTK, the default terminal and which integrations are on. Same settings, same code. Share it, paste someone else's to load their setup.",
                      "Всё в одной строке: цвета, палитра терминала, шрифты, оформление, анимации, обои, GTK, терминал по умолчанию и какие интеграции включены. Одинаковые настройки — одинаковый код. Делись им или вставь чужой, чтобы загрузить чужой сетап.")
        headerRight: AppButton { kind: "primary"; icon: "⧉"; text: L.t("Copy", "Копировать"); onClicked: backend.copyText(backend.shareCode) }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: codeText.implicitHeight + 20
            radius: Style.radiusSm
            color: Qt.rgba(0, 0, 0, 0.25)
            border.width: 1; border.color: Style.stroke
            TextEdit {
                id: codeText
                x: 12; y: 10
                width: parent.width - 24
                text: backend.shareCode
                readOnly: true
                selectByMouse: true
                wrapMode: TextEdit.WrapAnywhere
                color: Style.sub
                selectionColor: Style.alpha(Style.accent, 0.5)
                font.family: "monospace"; font.pixelSize: 12
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Field {
                id: codeIn
                Layout.fillWidth: true
                font.family: "monospace"
                placeholderText: L.t("Paste a code: HT1-…", "Вставь код: HT1-…")
                onTextChanged: value = text  // keep pasted text when focus leaves
                onAccepted: load()
                function load() { if (text.trim() && backend.loadCode(text)) { value = ""; text = "" } }
            }
            AppButton { icon: "📋"; tip: L.t("Paste from clipboard", "Вставить из буфера"); onClicked: codeIn.text = backend.clipboardText() }
            AppButton { icon: "⇣"; text: L.t("Load", "Загрузить"); enabledState: codeIn.text.trim() !== ""; onClicked: codeIn.load() }
        }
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
            text: card.current ? L.t("● in the editor", "● в редакторе") : card.modelData.builtin ? L.t("preset", "пресет") : L.t("my theme", "моя тема")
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
            CardAction { id: a1; glyph: "⧉"; tip: L.t("Duplicate", "Дублировать"); onHit: backend.duplicateTheme(card.modelData.id) }
            CardAction { id: a2; glyph: "✎"; tip: L.t("Rename", "Переименовать"); visible: !card.modelData.builtin
                  onHit: { page.actionId = card.modelData.id; page.actionName = card.modelData.name; renameDialog.open() } }
            CardAction { id: a3; glyph: "⇡"; tip: L.t("Export", "Экспорт"); onHit: { page.actionId = card.modelData.id; exportDialog.open() } }
            CardAction { id: a4; glyph: "🗑"; tip: L.t("Delete", "Удалить"); visible: !card.modelData.builtin
                  onHit: { page.actionId = card.modelData.id; page.actionName = card.modelData.name; deleteDialog.open() } }
        }
    }

    Section { text: L.t("My themes", "Мои темы") }
    Text {
        visible: backend.themes.filter(function(t) { return !t.builtin }).length === 0
        text: L.t("Nothing yet. Tune the look and press “Save”: the theme gets a name like “Theme 1”, “Theme 2”… or your own.", "Пока пусто. Настрой оформление и нажми «Сохранить» — тема получит имя «Тема 1», «Тема 2»… или своё.")
        color: Style.faint; font.pixelSize: 13
        wrapMode: Text.WordWrap; Layout.fillWidth: true
    }
    Flow {
        Layout.fillWidth: true
        spacing: 14
        Repeater { model: backend.themes.filter(function(t) { return !t.builtin }); delegate: ThemeCard {} }
    }
    Section { text: L.t("Built-in presets", "Готовые пресеты") }
    Flow {
        Layout.fillWidth: true
        spacing: 14
        Repeater { model: backend.themes.filter(function(t) { return t.builtin }); delegate: ThemeCard {} }
    }

    ModalDialog {
        id: renameDialog
        title: L.t("Rename theme", "Переименовать тему")
        withInput: true
        inputValue: page.actionName
        okText: L.t("Rename", "Переименовать")
        onAccepted: (v) => { if (v.trim()) backend.renameTheme(page.actionId, v) }
    }
    ModalDialog {
        id: deleteDialog
        title: L.t("Delete “" + page.actionName + "”?", "Удалить «" + page.actionName + "»?")
        message: L.t("The theme file will be deleted. System configs are not affected.", "Файл темы будет удалён. Конфиги системы это не затрагивает.")
        okText: L.t("Delete", "Удалить")
        danger: true
        onAccepted: backend.deleteTheme(page.actionId)
    }
    FileDialog {
        id: exportDialog
        title: L.t("Export theme", "Экспорт темы")
        fileMode: FileDialog.SaveFile
        defaultSuffix: "json"
        nameFilters: ["HyprTheme (*.json)"]
        onAccepted: backend.exportTheme(page.actionId, selectedFile)
    }
    FileDialog {
        id: importDialog
        title: L.t("Import theme", "Импорт темы")
        nameFilters: ["HyprTheme (*.json)"]
        onAccepted: backend.importTheme(selectedFile)
    }
}
