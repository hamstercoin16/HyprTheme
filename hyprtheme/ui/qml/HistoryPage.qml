import QtQuick
import QtQuick.Layouts

Page {
    id: page
    title: "История и откат"
    subtitle: "Перед каждым применением HyprTheme сохраняет копию всех затронутых конфигов. Отсюда можно вернуть любую версию — или самые первые, исходные."

    property string pendingId: ""
    property string pendingLabel: ""

    GlassCard {
        title: "Быстрые действия"
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            AppButton {
                icon: "↶"; text: "Отменить последнее применение"
                enabledState: backend.canUndoApply
                onClicked: backend.undoApply()
            }
            AppButton {
                kind: "danger"; icon: "⟲"; text: "Вернуть исходные конфиги"
                enabledState: backend.snapshots.length > 0
                onClicked: originalDialog.open()
            }
            Item { Layout.fillWidth: true }
        }
    }

    GlassCard {
        title: "Снимки"
        subtitle: backend.snapshots.length ? backend.snapshots.length + " шт., новые сверху. Снимок хранит конфиги такими, какими они были ДО действия." : ""
        Text {
            visible: backend.snapshots.length === 0
            text: "Пока ничего не применялось — твои конфиги не тронуты."
            color: Style.faint; font.pixelSize: 13
        }
        Repeater {
            model: backend.snapshots
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 64
                radius: 14
                color: rm.containsMouse ? Style.glassHi : Qt.rgba(0, 0, 0, 0.18)
                border.color: modelData.pinned ? Style.alpha(Style.accent, 0.5) : Style.stroke
                MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16; anchors.rightMargin: 12
                    spacing: 14
                    Rectangle {
                        width: 10; height: 10; radius: 5
                        color: modelData.pinned ? Style.accent : index === 0 ? Style.ok : Style.faint
                    }
                    ColumnLayout {
                        spacing: 2
                        Layout.fillWidth: true
                        Text {
                            text: (modelData.pinned ? "Исходные конфиги · " : "") + modelData.label
                            color: Style.text; font.pixelSize: 14
                            elide: Text.ElideRight; Layout.fillWidth: true
                        }
                        Text {
                            text: modelData.when + "  ·  было: " + (modelData.theme_name || "твои настройки")
                                  + "  ·  файлов: " + modelData.count
                            color: Style.sub; font.pixelSize: 12
                            elide: Text.ElideRight; Layout.fillWidth: true
                        }
                    }
                    AppButton {
                        text: "Откатить сюда"
                        onClicked: { page.pendingId = modelData.id; page.pendingLabel = modelData.when; restoreDialog.open() }
                    }
                }
            }
        }
    }

    ModalDialog {
        id: restoreDialog
        title: "Откатить конфиги?"
        message: "Файлы вернутся к состоянию на " + page.pendingLabel + ". Текущее состояние тоже сохранится снимком — откат можно отменить."
        okText: "Откатить"
        onAccepted: backend.restoreSnapshot(page.pendingId)
    }
    ModalDialog {
        id: originalDialog
        title: "Вернуть исходные конфиги?"
        message: "Все файлы вернутся к тому виду, что был до первого запуска HyprTheme, а изменения HyprTheme будут убраны. Текущее состояние сохранится снимком."
        okText: "Вернуть"
        danger: true
        onAccepted: backend.restoreOriginal()
    }
}
