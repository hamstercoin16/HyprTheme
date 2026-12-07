import QtQuick
import QtQuick.Layouts

Page {
    id: page
    title: "Интеграции"
    subtitle: "Что HyprTheme настраивает. Программы, которых нет в системе, пропускаются автоматически. Выключенные — не трогаются вообще."

    readonly property var info: ({
        hyprland: "Рамки, отступы, скругления, прозрачность, blur, тени, анимации. Применяется сразу через hyprctl.",
        waybar: "Цвета, шрифт и скругления панели. Перезагружается сигналом без перезапуска.",
        kitty: "Цвета, 16 ANSI, шрифт, прозрачность. Все окна kitty обновляются сразу.",
        alacritty: "Цвета и шрифт через import. Alacritty подхватывает изменения сам.",
        rofi: "Тема лаунчера. Видна при следующем открытии.",
        wofi: "Стиль лаунчера. Виден при следующем открытии.",
        gtk: "Цвета libadwaita/Adwaita, шрифт, тёмный режим, иконки и курсор (через gsettings).",
        kvantum: "Тема Qt-приложений, если указана на странице Appearance.",
        wallpaper: "Обои темы через awww / swww / hyprpaper."
    })

    GridLayout {
        Layout.fillWidth: true
        columns: page.width > 900 ? 2 : 1
        columnSpacing: Style.gap
        rowSpacing: Style.gap
        Repeater {
            model: backend.integrations
            GlassCard {
                Layout.alignment: Qt.AlignTop
                opacity: modelData.available ? 1 : 0.55
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 14
                    Rectangle {
                        width: 44; height: 44; radius: 14
                        color: modelData.available ? Style.alpha(Style.accent, 0.18) : Style.glass
                        Text { anchors.centerIn: parent; text: modelData.title.charAt(0); color: Style.accent
                               font.pixelSize: 20; font.weight: Font.Bold }
                    }
                    ColumnLayout {
                        spacing: 2
                        Layout.fillWidth: true
                        Text { text: modelData.title; color: Style.text; font.pixelSize: 15; font.weight: Font.DemiBold }
                        Text {
                            text: modelData.available ? "найдено" : "не установлено — пропускается"
                            color: modelData.available ? Style.ok : Style.faint
                            font.pixelSize: 12
                        }
                    }
                    BigSwitch {
                        compact: true
                        checked: modelData.enabled
                        onToggled: (v) => backend.setIntegrationEnabled(modelData.name, v)
                    }
                }
                Text {
                    text: page.info[modelData.name] || ""
                    color: Style.sub; font.pixelSize: 12
                    wrapMode: Text.WordWrap; Layout.fillWidth: true
                }
            }
        }
    }
}
