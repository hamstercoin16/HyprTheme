import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts

Page {
    id: page
    title: "Appearance"
    subtitle: "Скругления, рамки, прозрачность, blur и тени. Во время перетаскивания смотри превью справа — или включи Live, чтобы видеть изменения прямо на рабочем столе."
    readonly property var a: Style.t.appearance
    readonly property var g: Style.t.gtk

    component Grid2: GridLayout {
        Layout.fillWidth: true
        columns: page.width > 760 ? 2 : 1
        columnSpacing: 28
        rowSpacing: 6
    }

    GlassCard {
        title: "Окна и рамки"
        Grid2 {
            LabeledSlider { label: "Скругление углов"; from: 0; to: 40; suffix: " px"; value: page.a.rounding
                            onMoved: (v) => backend.setValue("appearance.rounding", v) }
            LabeledSlider { label: "Толщина рамки"; from: 0; to: 10; suffix: " px"; value: page.a.border_size
                            onMoved: (v) => backend.setValue("appearance.border_size", v) }
            LabeledSlider { label: "Внутренние отступы"; from: 0; to: 40; suffix: " px"; value: page.a.gaps_in
                            onMoved: (v) => backend.setValue("appearance.gaps_in", v) }
            LabeledSlider { label: "Внешние отступы"; from: 0; to: 80; suffix: " px"; value: page.a.gaps_out
                            onMoved: (v) => backend.setValue("appearance.gaps_out", v) }
        }
        BigSwitch {
            label: "Градиентная рамка"
            description: "Активная рамка переливается от «Рамка активная» к «Акцент 2»"
            checked: page.a.gradient_border
            onToggled: (v) => backend.setValue("appearance.gradient_border", v)
        }
    }

    GlassCard {
        title: "Прозрачность"
        Grid2 {
            LabeledSlider { label: "Активное окно"; from: 0.1; to: 1; stepSize: 0.01; decimals: 2; value: page.a.active_opacity
                            onMoved: (v) => backend.setValue("appearance.active_opacity", v) }
            LabeledSlider { label: "Неактивные окна"; from: 0.1; to: 1; stepSize: 0.01; decimals: 2; value: page.a.inactive_opacity
                            onMoved: (v) => backend.setValue("appearance.inactive_opacity", v) }
            LabeledSlider { label: "Панели и меню"; from: 0; to: 1; stepSize: 0.01; decimals: 2; value: page.a.panel_opacity
                            onMoved: (v) => backend.setValue("appearance.panel_opacity", v) }
            LabeledSlider { label: "Фон терминала"; from: 0.1; to: 1; stepSize: 0.01; decimals: 2; value: page.a.terminal_opacity
                            onMoved: (v) => backend.setValue("appearance.terminal_opacity", v) }
        }
        BigSwitch {
            label: "Затемнять неактивные окна"
            checked: page.a.dim_inactive
            onToggled: (v) => backend.setValue("appearance.dim_inactive", v)
        }
    }

    GlassCard {
        title: "Blur и тени"
        BigSwitch {
            label: "Размытие фона (blur)"
            description: "Стекло за полупрозрачными окнами и панелями"
            checked: page.a.blur_enabled
            onToggled: (v) => backend.setValue("appearance.blur_enabled", v)
        }
        Grid2 {
            LabeledSlider { label: "Радиус blur"; from: 1; to: 20; value: page.a.blur_size; enabledState: page.a.blur_enabled
                            onMoved: (v) => backend.setValue("appearance.blur_size", v) }
            LabeledSlider { label: "Проходы (интенсивность)"; from: 1; to: 6; value: page.a.blur_passes; enabledState: page.a.blur_enabled
                            onMoved: (v) => backend.setValue("appearance.blur_passes", v) }
        }
        BigSwitch {
            label: "Тени окон"
            checked: page.a.shadow_enabled
            onToggled: (v) => backend.setValue("appearance.shadow_enabled", v)
        }
        Grid2 {
            LabeledSlider { label: "Размер тени"; from: 0; to: 60; suffix: " px"; value: page.a.shadow_range; enabledState: page.a.shadow_enabled
                            onMoved: (v) => backend.setValue("appearance.shadow_range", v) }
            LabeledSlider { label: "Плотность тени"; from: 0; to: 1; stepSize: 0.01; decimals: 2; value: page.a.shadow_opacity; enabledState: page.a.shadow_enabled
                            onMoved: (v) => backend.setValue("appearance.shadow_opacity", v) }
        }
    }

    GlassCard {
        title: "Обои"
        subtitle: "Ставятся через awww / swww / hyprpaper — что найдётся в системе."
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Field {
                Layout.fillWidth: true
                value: Style.t.wallpaper.path
                placeholderText: "Путь к картинке (пусто — обои не меняются)"
                valid: !text || backend.fileExists(text)
                onCommitted: (v) => backend.setValue("wallpaper.path", v)
            }
            AppButton { text: "Выбрать…"; onClicked: wpDialog.open() }
            AppButton { icon: "✕"; tip: "Не менять обои"; onClicked: backend.setValue("wallpaper.path", "") }
        }
        ChoiceChips {
            label: "Переход"
            model: ["grow", "wipe", "fade", "wave", "outer", "simple"]
            current: Style.t.wallpaper.transition
            onPicked: (v) => backend.setValue("wallpaper.transition", v)
        }
        FileDialog {
            id: wpDialog
            title: "Выбери обои"
            nameFilters: ["Изображения (*.png *.jpg *.jpeg *.webp *.gif)"]
            onAccepted: backend.setWallpaper(selectedFile)
        }
    }

    GlassCard {
        title: "GTK, иконки, курсор, Kvantum"
        subtitle: "Пустое поле — оставить как у тебя сейчас. Имена — как в /usr/share/themes, /usr/share/icons."
        Grid2 {
            rowSpacing: 12
            ColumnLayout { spacing: 6; Text { text: "GTK-тема"; color: Style.sub; font.pixelSize: 12 }
                Field { Layout.fillWidth: true; value: page.g.theme; placeholderText: "например, adw-gtk3-dark"
                        onCommitted: (v) => backend.setValue("gtk.theme", v) } }
            ColumnLayout { spacing: 6; Text { text: "Иконки"; color: Style.sub; font.pixelSize: 12 }
                Field { Layout.fillWidth: true; value: page.g.icon_theme; placeholderText: "например, Papirus-Dark"
                        onCommitted: (v) => backend.setValue("gtk.icon_theme", v) } }
            ColumnLayout { spacing: 6; Text { text: "Курсор"; color: Style.sub; font.pixelSize: 12 }
                Field { Layout.fillWidth: true; value: page.g.cursor_theme; placeholderText: "например, Bibata-Modern-Ice"
                        onCommitted: (v) => backend.setValue("gtk.cursor_theme", v) } }
            ColumnLayout { spacing: 6; Text { text: "Kvantum (Qt)"; color: Style.sub; font.pixelSize: 12 }
                Field { Layout.fillWidth: true; value: Style.t.kvantum.theme; placeholderText: "например, KvGnomeDark"
                        onCommitted: (v) => backend.setValue("kvantum.theme", v) } }
        }
        LabeledSlider { label: "Размер курсора"; from: 8; to: 96; suffix: " px"; value: page.g.cursor_size
                        onMoved: (v) => backend.setValue("gtk.cursor_size", v) }
    }
}
