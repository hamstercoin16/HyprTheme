import QtQuick
import QtQuick.Layouts

Page {
    id: page
    title: L.t("Color Studio", "Цвета")
    subtitle: L.t("Pick a colour role and tune it. Colours go to Hyprland, Waybar, the terminal, the launcher and GTK.", "Выбери роль цвета и настрой её. Цвета применяются к Hyprland, Waybar, терминалу, лаунчеру и GTK.")

    readonly property var colors: Style.t.colors
    // "colors.<role>" or "term.<index>"
    property string target: "colors.accent"
    property string harmonyMode: "analogous"
    property bool genDark: Style.t.dark

    readonly property var roles: [
        ["background", L.t("Background", "Фон")], ["surface", L.t("Surface", "Поверхность")], ["overlay", L.t("Overlay", "Оверлей")],
        ["text", L.t("Text", "Текст")], ["subtext", L.t("Secondary text", "Вторичный текст")], ["accent", L.t("Accent", "Акцент")],
        ["accent2", L.t("Accent 2", "Акцент 2")], ["border_active", L.t("Active border", "Рамка активная")], ["border_inactive", L.t("Inactive border", "Рамка неактивная")],
        ["urgent", L.t("Urgent", "Срочное")], ["warning", L.t("Warning", "Предупреждение")], ["success", L.t("Success", "Успех")]
    ]
    readonly property var term: { Style.t; return backend.terminalColors() }
    readonly property string targetValue: target.indexOf("term.") === 0
        ? term[+target.split(".")[1]] : colors[target.split(".")[1]]
    readonly property string targetName: {
        if (target.indexOf("term.") === 0) return L.t("Terminal: color", "Терминал: color") + target.split(".")[1]
        for (var i = 0; i < roles.length; i++) if ("colors." + roles[i][0] === target) return roles[i][1]
        return target
    }

    function assign(hex) {
        if (target.indexOf("term.") === 0) backend.setTerminalColor(+target.split(".")[1], hex)
        else backend.setValue(target, hex)
    }

    GridLayout {
        Layout.fillWidth: true
        columns: page.width > 900 ? 2 : 1
        columnSpacing: Style.gap
        rowSpacing: Style.gap

        GlassCard {
            title: L.t("Theme palette", "Палитра темы")
            subtitle: L.t("Text-to-background contrast: ", "Контраст текста к фону: ") + backend.contrast(page.colors.text, page.colors.background).toFixed(1)
                      + (backend.contrast(page.colors.text, page.colors.background) < 4.5 ? L.t("  ⚠ low", "  ⚠ низкий") : "  ✓")
            Layout.alignment: Qt.AlignTop
            Flow {
                Layout.fillWidth: true
                spacing: 14
                Repeater {
                    model: page.roles
                    Swatch {
                        width: 78
                        swatch: page.colors[modelData[0]]
                        caption: modelData[1]
                        selected: page.target === "colors." + modelData[0]
                        onClicked: page.target = "colors." + modelData[0]
                    }
                }
            }
            BigSwitch {
                label: L.t("Dark theme", "Тёмная тема")
                description: L.t("Tells GTK/libadwaita to prefer the dark variant", "Сообщает GTK/libadwaita предпочитать тёмный вариант")
                checked: Style.t.dark
                onToggled: (v) => backend.setValue("dark", v)
            }
        }

        GlassCard {
            title: page.targetName
            subtitle: L.t("HEX, RGB or HSL, whichever you like", "HEX, RGB или HSL — как удобнее")
            Layout.alignment: Qt.AlignTop
            headerRight: Rectangle {
                width: 56; height: 30; radius: 15
                color: page.targetValue
                border.color: Style.strokeHi
                Behavior on color { ColorAnimation { duration: 150 } }
            }
            ColorPicker {
                Layout.fillWidth: true
                value: page.targetValue
                onPicked: (hex) => page.assign(hex)
            }
        }
    }

    GlassCard {
        title: L.t("Harmonious scheme generator", "Генератор гармоничных схем")
        subtitle: L.t("Takes the accent and builds colours by colour-wheel rules. Click a swatch to assign it to the selected role.", "Берёт акцент и строит цвета по правилам цветового круга. Клик по образцу — назначить его выбранной роли.")
        ChoiceChips {
            model: backend.harmonies
            labels: ({ complementary: L.t("Complementary", "Комплементарная"), analogous: L.t("Analogous", "Аналоговая"), triadic: L.t("Triadic", "Триада"),
                       split: L.t("Split", "Раздельная"), tetradic: L.t("Tetradic", "Тетрада"), monochrome: L.t("Monochrome", "Монохром") })
            current: page.harmonyMode
            onPicked: (v) => page.harmonyMode = v
        }
        Row {
            spacing: 12
            Repeater {
                model: backend.harmony(page.colors.accent, page.harmonyMode)
                Swatch {
                    swatch: modelData
                    caption: modelData
                    size: 52
                    onClicked: page.assign(modelData)
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 16
            BigSwitch {
                compact: true
                label: page.genDark ? L.t("Dark", "Тёмная") : L.t("Light", "Светлая")
                checked: page.genDark
                onToggled: (v) => page.genDark = v
            }
            Item { Layout.fillWidth: true }
            AppButton {
                kind: "primary"
                icon: "✦"
                text: L.t("Generate the whole scheme from the accent", "Сгенерировать всю схему от акцента")
                onClicked: backend.generateScheme(page.colors.accent, page.harmonyMode, page.genDark)
            }
        }
    }

    GlassCard {
        title: L.t("Ready-made palettes", "Готовые палитры")
        subtitle: L.t("Takes only the preset's colours; your fonts and appearance stay.", "Берёт только цвета пресета — шрифты и оформление остаются твоими.")
        Flow {
            Layout.fillWidth: true
            spacing: 12
            Repeater {
                model: backend.themes
                Rectangle {
                    id: pcard
                    width: 168; height: 64
                    radius: 14
                    color: modelData.colors.background
                    border.color: pm.containsMouse ? modelData.colors.accent : Style.stroke
                    border.width: pm.containsMouse ? 2 : 1
                    Text {
                        x: 12; y: 10
                        text: modelData.name
                        color: modelData.colors.text
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        width: parent.width - 24
                    }
                    Row {
                        x: 12; y: 36
                        spacing: 4
                        Repeater {
                            model: ["accent", "accent2", "success", "warning", "urgent", "surface"]
                            Rectangle { width: 18; height: 14; radius: 4; color: pcard.colorsOf[modelData] }
                        }
                    }
                    readonly property var colorsOf: modelData.colors
                    MouseArea {
                        id: pm
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: backend.setColors(modelData.colors)
                    }
                }
            }
        }
    }

    GlassCard {
        title: L.t("Terminal: 16 ANSI colours", "Терминал — 16 цветов ANSI")
        subtitle: L.t("Used by every terminal: Kitty, Alacritty, Foot, Ghostty, WezTerm, Konsole and others. In automatic mode they are derived from the theme palette.", "Используются во всех терминалах: Kitty, Alacritty, Foot, Ghostty, WezTerm, Konsole и других. В автоматическом режиме выводятся из палитры темы.")
        BigSwitch {
            label: L.t("Automatically from the palette", "Автоматически из палитры")
            checked: Style.t.terminal.length === 0
            onToggled: (v) => backend.setTerminalAuto(v)
        }
        Grid {
            columns: 8
            spacing: 10
            Repeater {
                model: 16
                Swatch {
                    swatch: page.term[index]
                    caption: String(index)
                    size: 38
                    selected: page.target === "term." + index
                    onClicked: page.target = "term." + index
                }
            }
        }
    }
}
