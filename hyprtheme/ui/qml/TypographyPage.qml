import QtQuick
import QtQuick.Layouts

Page {
    id: page
    title: L.t("Typography", "Шрифты")
    subtitle: L.t("The interface font goes to GTK, Waybar and launchers; the monospace one to terminals.", "Шрифт интерфейса уходит в GTK, Waybar и лаунчеры; моноширинный — в терминалы.")
    readonly property var f: Style.t.fonts
    readonly property var c: Style.t.colors

    GridLayout {
        Layout.fillWidth: true
        columns: page.width > 900 ? 2 : 1
        columnSpacing: Style.gap
        rowSpacing: Style.gap

        GlassCard {
            title: L.t("Interface font", "Шрифт интерфейса")
            subtitle: page.f.ui
            Layout.alignment: Qt.AlignTop
            FontPicker {
                families: backend.fontFamilies
                current: page.f.ui
                onPicked: (fam) => backend.setValue("fonts.ui", fam)
            }
            LabeledSlider {
                label: L.t("Size", "Размер"); from: 6; to: 24; suffix: " pt"
                value: page.f.ui_size
                onMoved: (v) => backend.setValue("fonts.ui_size", v)
            }
            ChoiceChips {
                label: L.t("Weight", "Толщина")
                model: [300, 400, 500, 600, 700, 800]
                labels: ({ 300: "Light", 400: "Regular", 500: "Medium", 600: "Semibold", 700: "Bold", 800: "Heavy" })
                current: page.f.ui_weight
                onPicked: (v) => backend.setValue("fonts.ui_weight", v)
            }
        }

        GlassCard {
            title: L.t("Monospace font", "Моноширинный шрифт")
            subtitle: page.f.mono
            Layout.alignment: Qt.AlignTop
            FontPicker {
                families: backend.monoFamilies
                current: page.f.mono
                mono: true
                onPicked: (fam) => backend.setValue("fonts.mono", fam)
            }
            LabeledSlider {
                label: L.t("Size", "Размер"); from: 6; to: 24; suffix: " pt"
                value: page.f.mono_size
                onMoved: (v) => backend.setValue("fonts.mono_size", v)
            }
        }
    }

    GlassCard {
        title: L.t("Preview", "Предпросмотр")
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: pcol.implicitHeight + 40
            radius: Style.radiusSm
            color: page.c.background
            border.color: Style.stroke
            ColumnLayout {
                id: pcol
                x: 20; y: 20
                width: parent.width - 40
                spacing: 10
                Text {
                    text: L.t("Sphinx of black quartz, judge my vow", "Съешь же ещё этих мягких французских булок")
                    font.family: page.f.ui
                    font.pixelSize: page.f.ui_size * 2.2
                    font.weight: Math.min(900, page.f.ui_weight + 100)
                    color: page.c.text
                    wrapMode: Text.WordWrap; Layout.fillWidth: true
                }
                Text {
                    text: "The quick brown fox jumps over the lazy dog. 0123456789 — «Ёё» & @#%"
                    font.family: page.f.ui
                    font.pixelSize: page.f.ui_size * 1.35
                    font.weight: page.f.ui_weight
                    color: page.c.subtext
                    wrapMode: Text.WordWrap; Layout.fillWidth: true
                }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: code.implicitHeight + 24
                    radius: 8
                    color: page.c.surface
                    Text {
                        id: code
                        x: 14; y: 12
                        textFormat: Text.StyledText
                        font.family: page.f.mono
                        font.pixelSize: page.f.mono_size * 1.3
                        color: page.c.text
                        text: "<font color='" + page.c.accent2 + "'>def</font> <font color='" + page.c.accent + "'>apply</font>(theme):<br>"
                            + "&nbsp;&nbsp;&nbsp;&nbsp;<font color='" + page.c.accent2 + "'>return</font> engine.apply(theme, <font color='"
                            + page.c.success + "'>\"live\"</font>)  <font color='" + page.c.subtext + "'># != -> => 0O Il1</font>"
                    }
                }
            }
        }
    }
}
