import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

// "Подобрать обои": searches Pinterest for wallpapers in the theme colour.
// Two views in one popup: the start (Фильтры / search) and the filter editor.
// Chosen topics are saved; the user's own filters live only until the next
// search (or until the app closes).
Popup {
    id: d
    property bool editing: false
    property var draft: []          // topic keys while editing
    property var custom: []         // own filters, one-off
    property var customDraft: []

    readonly property var saved: backend.pinterestFilters
    readonly property bool hasFilters: saved.length > 0 || custom.length > 0

    parent: Overlay.overlay
    anchors.centerIn: parent
    width: Math.min(560, parent ? parent.width - 40 : 560)
    modal: true
    focus: true
    padding: 24
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    onOpened: editing = false
    onClosed: editing = false

    function labelOf(key) {
        var t = backend.pinterestTopics
        for (var i = 0; i < t.length; i++) if (t[i].key === key) return t[i].label
        return key
    }
    function summary() {
        var out = saved.map(labelOf).concat(custom)
        return out.join(", ")
    }
    function startEditing() {
        draft = saved.slice()
        customDraft = custom.slice()
        addField.text = ""
        editing = true
    }
    function toggle(key) {
        var i = draft.indexOf(key)
        var next = draft.slice()
        if (i >= 0) next.splice(i, 1); else next.push(key)
        draft = next
    }
    function addCustom() {
        var t = addField.text.trim()
        addField.text = ""
        if (t === "" || customDraft.indexOf(t) >= 0) return
        customDraft = customDraft.concat([t])
    }
    function removeCustom(t) { customDraft = customDraft.filter(function(x) { return x !== t }) }
    function saveFilters() {
        if (addField.text.trim() !== "") addCustom()
        backend.setPinterestFilters(draft)
        custom = customDraft.slice()
        editing = false
    }
    function search() {
        backend.pinterestSearch(custom)
        custom = []     // own filters are used once
        close()
    }

    Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.55) }
    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 160 }
        NumberAnimation { property: "scale"; from: 0.94; to: 1; duration: 220; easing.type: Easing.OutBack }
    }
    exit: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 120 } }

    background: Rectangle { radius: 22; color: "#161823"; border.color: Style.strokeHi }

    component Chip: Rectangle {
        id: chip
        property string label: ""
        property bool on: false
        property bool removable: false
        signal clicked()
        height: 34
        width: chipRow.implicitWidth + 28
        radius: 17
        color: on ? Style.alpha(Style.accent, 0.22) : (cm.containsMouse ? Style.glassHi : Style.glass)
        border.color: on ? Style.accent : Style.stroke
        Behavior on color { ColorAnimation { duration: Style.fast } }
        Row {
            id: chipRow
            anchors.centerIn: parent
            spacing: 6
            Text {
                text: chip.label
                color: chip.on ? Style.text : Style.sub
                font.pixelSize: 13
                font.weight: chip.on ? Font.DemiBold : Font.Normal
            }
            Text { visible: chip.removable; text: "✕"; color: Style.faint; font.pixelSize: 11; anchors.verticalCenter: parent.verticalCenter }
        }
        MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: chip.clicked() }
    }

    contentItem: ColumnLayout {
        spacing: 16

        Text {
            text: d.editing ? L.t("Filters", "Фильтры") : L.t("Find wallpapers", "Подобрать обои")
            color: Style.text; font.pixelSize: 18; font.weight: Font.DemiBold
        }
        Text {
            Layout.fillWidth: true
            color: Style.sub; font.pixelSize: 13; wrapMode: Text.WordWrap
            textFormat: Text.StyledText
            readonly property string colorName: { L.lang; return backend.colorName(Style.t.colors.accent) }
            text: d.editing
                ? L.t("Mark what you like. Each search takes one of the marked topics, so every time there is something new. Your own filter works for one search only.",
                      "Отметь, что тебе нравится. При поиске берётся одна из отмеченных тем, так что каждый раз будет что-то новое. Свой фильтр действует только на один поиск.")
                : d.hasFilters
                  ? L.t("Searching Pinterest for <b>" + colorName + "</b> wallpapers (the theme colour) by filters: <b>" + d.summary() + "</b>.",
                        "Ищу в Pinterest <b>" + colorName + "</b> обои (цвет темы) по фильтрам: <b>" + d.summary() + "</b>.")
                  : L.t("Searching Pinterest for wallpapers in the theme colour: <b>" + colorName + "</b>. To search by favourite topics (anime, games, nature…), set up filters.",
                        "Ищу в Pinterest обои под цвет темы — <b>" + colorName + "</b>. Чтобы искать по любимым темам (аниме, игры, природа…), настрой фильтры.")
        }

        // ---------------- filter editor
        Flow {
            visible: d.editing
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: backend.pinterestTopics
                Chip {
                    required property var modelData
                    label: modelData.label
                    on: d.draft.indexOf(modelData.key) >= 0
                    onClicked: d.toggle(modelData.key)
                }
            }
            Repeater {
                model: d.customDraft
                Chip {
                    required property string modelData
                    label: modelData
                    on: true
                    removable: true
                    onClicked: d.removeCustom(modelData)
                }
            }
        }
        RowLayout {
            visible: d.editing
            Layout.fillWidth: true
            spacing: 8
            Field {
                id: addField
                Layout.fillWidth: true
                placeholderText: L.t("Your own filter, e.g. genshin, autumn, kittens…", "Свой фильтр, например: genshin, осень, котики…")
                onAccepted: d.addCustom()
            }
            AppButton { icon: "＋"; text: L.t("Add filter", "Добавить фильтр"); onClicked: d.addCustom() }
        }

        // ---------------- buttons
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            AppButton {
                visible: !d.editing
                icon: "⚙"; text: L.t("Filters", "Фильтры")
                onClicked: d.startEditing()
            }
            AppButton {
                visible: d.editing
                text: L.t("Cancel", "Отменить")
                onClicked: d.editing = false
            }
            Item { Layout.fillWidth: true }
            AppButton {
                visible: d.editing
                kind: "primary"; icon: "✓"; text: L.t("Save filters", "Сохранить фильтры")
                onClicked: d.saveFilters()
            }
            AppButton {
                visible: !d.editing
                kind: "primary"; icon: "🔍"
                text: d.hasFilters ? L.t("Search", "Начать поиск") : L.t("Find wallpapers", "Подобрать обои")
                onClicked: d.search()
            }
        }
    }
}
