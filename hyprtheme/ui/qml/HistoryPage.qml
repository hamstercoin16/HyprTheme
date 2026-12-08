import QtQuick
import QtQuick.Layouts

Page {
    id: page
    title: L.t("History and rollback", "История и откат")
    subtitle: L.t("Before every apply HyprTheme saves a copy of every config it touches. From here you can bring back any version, or the very first, original ones.", "Перед каждым применением HyprTheme сохраняет копию всех затронутых конфигов. Отсюда можно вернуть любую версию — или самые первые, исходные.")

    property string pendingId: ""
    property string pendingLabel: ""
    readonly property int deletable: backend.snapshots.filter(function(s) { return !s.pinned }).length

    // ---- multi-select
    property bool selecting: false
    property var selected: []       // snapshot ids; reassigned (not mutated) so bindings update
    function isSelected(id) { return selected.indexOf(id) >= 0 }
    function toggle(id) {
        var s = selected.slice()
        var i = s.indexOf(id)
        if (i >= 0) s.splice(i, 1); else s.push(id)
        selected = s
    }
    readonly property bool allSelected: deletable > 0 && selected.length === deletable
    function selectAll() {
        selected = allSelected ? []
                 : backend.snapshots.filter(function(s) { return !s.pinned }).map(function(s) { return s.id })
    }
    function stopSelecting() { selecting = false; selected = [] }
    Connections {
        target: backend
        // drop ids that no longer exist (deleted, pruned, restored)
        function onSnapshotsChanged() {
            var ids = backend.snapshots.map(function(s) { return s.id })
            page.selected = page.selected.filter(function(id) { return ids.indexOf(id) >= 0 })
            if (page.deletable === 0) page.selecting = false
        }
    }

    // Stored labels are English ("apply <theme>", "before restore of <id>").
    function labelOf(s) {
        if (!L.ru) return s
        if (s.indexOf("apply ") === 0) return "Применение «" + s.substring(6) + "»"
        if (s.indexOf("before restore of ") === 0) return "Перед откатом к " + s.substring(18)
        return s
    }

    GlassCard {
        title: L.t("Quick actions", "Быстрые действия")
        Flow {
            Layout.fillWidth: true
            spacing: 10
            AppButton {
                icon: "↶"; text: L.t("Undo the last apply", "Отменить последнее применение")
                enabledState: backend.canUndoApply
                onClicked: backend.undoApply()
            }
            AppButton {
                icon: "⟲"; text: L.t("Restore the original configs", "Вернуть исходные конфиги")
                enabledState: backend.snapshots.length > 0
                onClicked: originalDialog.open()
            }
            AppButton {
                kind: "danger"; icon: "🗑"; text: L.t("Clear snapshots", "Очистить снимки")
                enabledState: page.deletable > 0
                onClicked: clearDialog.open()
            }
        }
    }

    GlassCard {
        title: L.t("Snapshots", "Снимки")
        subtitle: backend.snapshots.length ? backend.snapshots.length + L.t(", newest first. A snapshot keeps the configs as they were BEFORE the action.", " шт., новые сверху. Снимок хранит конфиги такими, какими они были ДО действия.") : ""
        headerRight: AppButton {
            visible: page.deletable > 0
            icon: page.selecting ? "✕" : "☑"
            text: page.selecting ? L.t("Cancel", "Отмена") : L.t("Select", "Выбрать")
            tip: page.selecting ? "" : L.t("Select several snapshots to delete them", "Выбрать несколько снимков, чтобы удалить их")
            onClicked: page.selecting ? page.stopSelecting() : page.selecting = true
        }
        Rectangle { // selection toolbar
            visible: page.selecting
            Layout.fillWidth: true
            implicitHeight: selBar.implicitHeight + 20
            radius: 14
            color: Style.alpha(Style.accent, 0.10)
            border.color: Style.alpha(Style.accent, 0.35)
            Flow {
                id: selBar
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 10 }
                spacing: 10
                Text {
                    height: 38
                    verticalAlignment: Text.AlignVCenter
                    leftPadding: 6; rightPadding: 6
                    text: page.selected.length ? L.t("Selected: ", "Выбрано: ") + page.selected.length : L.t("Tick the snapshots", "Отметь снимки галочками")
                    color: Style.text; font.pixelSize: 13; font.weight: Font.DemiBold
                }
                AppButton {
                    icon: page.allSelected ? "☐" : "☑"
                    text: page.allSelected ? L.t("Deselect all", "Снять все") : L.t("Select all", "Выбрать все")
                    onClicked: page.selectAll()
                }
                AppButton {
                    kind: "danger"; icon: "🗑"
                    text: L.t("Delete selected", "Удалить выбранные") + (page.selected.length ? " (" + page.selected.length + ")" : "")
                    enabledState: page.selected.length > 0
                    onClicked: deleteManyDialog.open()
                }
            }
        }
        Text {
            visible: backend.snapshots.length === 0
            text: L.t("Nothing has been applied yet: your configs are untouched.", "Пока ничего не применялось — твои конфиги не тронуты.")
            color: Style.faint; font.pixelSize: 13
        }
        Repeater {
            model: backend.snapshots
            Rectangle {
                id: row
                readonly property bool checkable: page.selecting && !modelData.pinned
                readonly property bool checked: page.isSelected(modelData.id)
                Layout.fillWidth: true
                implicitHeight: 64
                radius: 14
                color: checked ? Style.alpha(Style.accent, 0.12) : rm.containsMouse ? Style.glassHi : Qt.rgba(0, 0, 0, 0.18)
                border.color: checked || modelData.pinned ? Style.alpha(Style.accent, 0.5) : Style.stroke
                opacity: page.selecting && modelData.pinned ? 0.5 : 1
                Behavior on color { ColorAnimation { duration: Style.fast } }
                MouseArea {
                    id: rm
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: row.checkable ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: if (row.checkable) page.toggle(modelData.id)
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16; anchors.rightMargin: 12
                    spacing: 14
                    Rectangle { // status dot, or checkbox while selecting
                        visible: !page.selecting
                        width: 10; height: 10; radius: 5
                        color: modelData.pinned ? Style.accent : index === 0 ? Style.ok : Style.faint
                    }
                    Rectangle {
                        visible: page.selecting
                        width: 20; height: 20; radius: 6
                        color: row.checked ? Style.accent : "transparent"
                        border.width: row.checked ? 0 : 1.5
                        border.color: row.checkable ? Style.strokeHi : Style.stroke
                        Text {
                            anchors.centerIn: parent
                            text: modelData.pinned ? "🔒" : "✓"
                            visible: row.checked || modelData.pinned
                            color: Style.textOn(Style.accent)
                            font.pixelSize: modelData.pinned ? 10 : 13
                            font.weight: Font.Bold
                        }
                    }
                    ColumnLayout {
                        spacing: 2
                        Layout.fillWidth: true
                        Text {
                            text: (modelData.pinned ? L.t("Original configs · ", "Исходные конфиги · ") : "") + page.labelOf(modelData.label)
                            color: Style.text; font.pixelSize: 14
                            elide: Text.ElideRight; Layout.fillWidth: true
                        }
                        Text {
                            text: modelData.when + L.t("  ·  was: ", "  ·  было: ") + (modelData.theme_name || L.t("your own settings", "твои настройки"))
                                  + L.t("  ·  files: ", "  ·  файлов: ") + modelData.count
                            color: Style.sub; font.pixelSize: 12
                            elide: Text.ElideRight; Layout.fillWidth: true
                        }
                    }
                    AppButton {
                        visible: !page.selecting
                        text: L.t("Roll back here", "Откатить сюда")
                        onClicked: { page.pendingId = modelData.id; page.pendingLabel = modelData.when; restoreDialog.open() }
                    }
                    AppButton { // hidden (but still taking space) on the pinned row, so buttons line up
                        visible: !page.selecting
                        opacity: modelData.pinned ? 0 : 1
                        enabledState: !modelData.pinned
                        kind: "danger"; icon: "✕"
                        tip: modelData.pinned ? "" : L.t("Delete snapshot", "Удалить снимок")
                        onClicked: { page.pendingId = modelData.id; page.pendingLabel = modelData.when; deleteDialog.open() }
                    }
                }
            }
        }
    }

    ModalDialog {
        id: restoreDialog
        title: L.t("Roll back the configs?", "Откатить конфиги?")
        message: L.t("Files go back to how they were on " + page.pendingLabel + ". The current state is saved as a snapshot too, so the rollback can be undone.",
                      "Файлы вернутся к состоянию на " + page.pendingLabel + ". Текущее состояние тоже сохранится снимком — откат можно отменить.")
        okText: L.t("Roll back", "Откатить")
        onAccepted: backend.restoreSnapshot(page.pendingId)
    }
    ModalDialog {
        id: deleteDialog
        title: L.t("Delete snapshot?", "Удалить снимок?")
        message: L.t("The snapshot from " + page.pendingLabel + " will be deleted for good; you won't be able to roll back to it. Configs won't change.",
                      "Снимок от " + page.pendingLabel + " будет удалён навсегда, откатиться к нему больше не получится. Конфиги не изменятся.")
        okText: L.t("Delete", "Удалить")
        danger: true
        onAccepted: backend.deleteSnapshot(page.pendingId)
    }
    ModalDialog {
        id: deleteManyDialog
        title: L.t("Delete selected snapshots?", "Удалить выбранные снимки?")
        message: L.t("Snapshots: " + page.selected.length + ". They will be deleted for good; you won't be able to roll back to them. Configs won't change.",
                      "Снимков: " + page.selected.length + ". Они будут удалены навсегда, откатиться к ним больше не получится. Конфиги не изменятся.")
        okText: L.t("Delete", "Удалить")
        danger: true
        onAccepted: { backend.deleteSnapshots(page.selected); page.stopSelecting() }
    }
    ModalDialog {
        id: clearDialog
        title: L.t("Clear snapshots?", "Очистить снимки?")
        message: L.t("All snapshots (" + page.deletable + ") will be deleted except the original configs, which you can still go back to. Undoing the last apply will no longer be possible. Configs won't change.",
                      "Будут удалены все снимки (" + page.deletable + "), кроме исходных конфигов: к ним по-прежнему можно вернуться. Отменить последнее применение станет нельзя. Конфиги не изменятся.")
        okText: L.t("Clear", "Очистить")
        danger: true
        onAccepted: backend.clearSnapshots()
    }
    ModalDialog {
        id: originalDialog
        title: L.t("Restore the original configs?", "Вернуть исходные конфиги?")
        message: L.t("All files go back to how they were before HyprTheme first ran, and HyprTheme's changes are removed. The current state is saved as a snapshot.", "Все файлы вернутся к тому виду, что был до первого запуска HyprTheme, а изменения HyprTheme будут убраны. Текущее состояние сохранится снимком.")
        okText: L.t("Restore", "Вернуть")
        danger: true
        onAccepted: backend.restoreOriginal()
    }
}
