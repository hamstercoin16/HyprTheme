import QtQuick
import QtQuick.Layouts

Page {
    id: page
    title: L.t("Integrations", "Интеграции")
    subtitle: L.t("What HyprTheme configures. Programs that aren't installed are skipped automatically. Disabled ones are not touched at all.", "Что HyprTheme настраивает. Программы, которых нет в системе, пропускаются автоматически. Выключенные — не трогаются вообще.")

    readonly property var info: ({
        hyprland: L.t("Borders, gaps, rounding, opacity, blur, shadows, animations. Applied at once through hyprctl.", "Рамки, отступы, скругления, прозрачность, blur, тени, анимации. Применяется сразу через hyprctl."),
        waybar: L.t("Bar colours, font and rounding. Reloaded with a signal, no restart.", "Цвета, шрифт и скругления панели. Перезагружается сигналом без перезапуска."),
        kitty: L.t("Colours, 16 ANSI, font, opacity. Every kitty window updates at once.", "Цвета, 16 ANSI, шрифт, прозрачность. Все окна kitty обновляются сразу."),
        alacritty: L.t("Colours and font through import. Alacritty picks up changes by itself.", "Цвета и шрифт через import. Alacritty подхватывает изменения сам."),
        rofi: L.t("Launcher theme. Visible the next time it opens.", "Тема лаунчера. Видна при следующем открытии."),
        wofi: L.t("Launcher style. Visible the next time it opens.", "Стиль лаунчера. Виден при следующем открытии."),
        gtk: L.t("libadwaita/Adwaita colours, font, dark mode, icons and cursor (through gsettings).", "Цвета libadwaita/Adwaita, шрифт, тёмный режим, иконки и курсор (через gsettings)."),
        kvantum: L.t("Qt app theme, if set on the Appearance page.", "Тема Qt-приложений, если указана на странице «Оформление»."),
        wallpaper: L.t("Theme wallpaper through awww / swww / hyprpaper.", "Обои темы через awww / swww / hyprpaper.")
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
                            text: modelData.available ? L.t("found", "найдено") : L.t("not installed, skipped", "не установлено — пропускается")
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
