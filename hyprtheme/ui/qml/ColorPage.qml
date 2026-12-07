import QtQuick
import QtQuick.Layouts

Page {
    id: page
    title: "Color Studio"
    subtitle: "Выбери роль цвета и настрой её. Цвета применяются к Hyprland, Waybar, терминалу, лаунчеру и GTK."

    readonly property var colors: Style.t.colors
    // "colors.<role>" or "term.<index>"
    property string target: "colors.accent"
    property string harmonyMode: "analogous"
    property bool genDark: Style.t.dark

    readonly property var roles: [
        ["background", "Фон"], ["surface", "Поверхность"], ["overlay", "Оверлей"],
        ["text", "Текст"], ["subtext", "Вторичный текст"], ["accent", "Акцент"],
        ["accent2", "Акцент 2"], ["border_active", "Рамка активная"], ["border_inactive", "Рамка неактивная"],
        ["urgent", "Срочное"], ["warning", "Предупреждение"], ["success", "Успех"]
    ]
    readonly property var term: { Style.t; return backend.terminalColors() }
    readonly property string targetValue: target.indexOf("term.") === 0
        ? term[+target.split(".")[1]] : colors[target.split(".")[1]]
    readonly property string targetName: {
        if (target.indexOf("term.") === 0) return "Терминал: color" + target.split(".")[1]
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
            title: "Палитра темы"
            subtitle: "Контраст текста к фону: " + backend.contrast(page.colors.text, page.colors.background).toFixed(1)
                      + (backend.contrast(page.colors.text, page.colors.background) < 4.5 ? "  ⚠ низкий" : "  ✓")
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
                label: "Тёмная тема"
                description: "Сообщает GTK/libadwaita предпочитать тёмный вариант"
                checked: Style.t.dark
                onToggled: (v) => backend.setValue("dark", v)
            }
        }

        GlassCard {
            title: page.targetName
            subtitle: "HEX, RGB или HSL — как удобнее"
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
        title: "Генератор гармоничных схем"
        subtitle: "Берёт акцент и строит цвета по правилам цветового круга. Клик по образцу — назначить его выбранной роли."
        ChoiceChips {
            model: backend.harmonies
            labels: ({ complementary: "Комплементарная", analogous: "Аналоговая", triadic: "Триада",
                       split: "Раздельная", tetradic: "Тетрада", monochrome: "Монохром" })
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
                label: page.genDark ? "Тёмная" : "Светлая"
                checked: page.genDark
                onToggled: (v) => page.genDark = v
            }
            Item { Layout.fillWidth: true }
            AppButton {
                kind: "primary"
                icon: "✦"
                text: "Сгенерировать всю схему от акцента"
                onClicked: backend.generateScheme(page.colors.accent, page.harmonyMode, page.genDark)
            }
        }
    }

    GlassCard {
        title: "Готовые палитры"
        subtitle: "Берёт только цвета пресета — шрифты и оформление остаются твоими."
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
        title: "Терминал — 16 цветов ANSI"
        subtitle: "Используются в Kitty и Alacritty. В автоматическом режиме выводятся из палитры темы."
        BigSwitch {
            label: "Автоматически из палитры"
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
