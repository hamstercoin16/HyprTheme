import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts

Page {
    id: page
    title: L.t("Appearance", "Оформление")
    subtitle: L.t("Rounding, borders, opacity, blur and shadows. Watch the preview on the right while dragging, or turn on Live to see changes right on the desktop.", "Скругления, рамки, прозрачность, blur и тени. Во время перетаскивания смотри превью справа — или включи Live, чтобы видеть изменения прямо на рабочем столе.")
    readonly property var a: Style.t.appearance
    readonly property var g: Style.t.gtk

    component Grid2: GridLayout {
        Layout.fillWidth: true
        columns: page.width > 760 ? 2 : 1
        columnSpacing: 28
        rowSpacing: 6
    }

    GlassCard {
        title: L.t("Windows and borders", "Окна и рамки")
        Grid2 {
            LabeledSlider { label: L.t("Corner rounding", "Скругление углов"); from: 0; to: 40; suffix: " px"; value: page.a.rounding
                            onMoved: (v) => backend.setValue("appearance.rounding", v) }
            LabeledSlider { label: L.t("Border width", "Толщина рамки"); from: 0; to: 10; suffix: " px"; value: page.a.border_size
                            onMoved: (v) => backend.setValue("appearance.border_size", v) }
            LabeledSlider { label: L.t("Inner gaps", "Внутренние отступы"); from: 0; to: 40; suffix: " px"; value: page.a.gaps_in
                            onMoved: (v) => backend.setValue("appearance.gaps_in", v) }
            LabeledSlider { label: L.t("Outer gaps", "Внешние отступы"); from: 0; to: 80; suffix: " px"; value: page.a.gaps_out
                            onMoved: (v) => backend.setValue("appearance.gaps_out", v) }
        }
        BigSwitch {
            label: L.t("Gradient border", "Градиентная рамка")
            description: L.t("The active border blends from “Active border” to “Accent 2”", "Активная рамка переливается от «Рамка активная» к «Акцент 2»")
            checked: page.a.gradient_border
            onToggled: (v) => backend.setValue("appearance.gradient_border", v)
        }
    }

    GlassCard {
        title: L.t("Opacity", "Прозрачность")
        Grid2 {
            LabeledSlider { label: L.t("Active window", "Активное окно"); from: 0.1; to: 1; stepSize: 0.01; decimals: 2; value: page.a.active_opacity
                            onMoved: (v) => backend.setValue("appearance.active_opacity", v) }
            LabeledSlider { label: L.t("Inactive windows", "Неактивные окна"); from: 0.1; to: 1; stepSize: 0.01; decimals: 2; value: page.a.inactive_opacity
                            onMoved: (v) => backend.setValue("appearance.inactive_opacity", v) }
            LabeledSlider { label: L.t("Panels and menus", "Панели и меню"); from: 0; to: 1; stepSize: 0.01; decimals: 2; value: page.a.panel_opacity
                            onMoved: (v) => backend.setValue("appearance.panel_opacity", v) }
            LabeledSlider { label: L.t("Terminal background", "Фон терминала"); from: 0.1; to: 1; stepSize: 0.01; decimals: 2; value: page.a.terminal_opacity
                            onMoved: (v) => backend.setValue("appearance.terminal_opacity", v) }
        }
        BigSwitch {
            label: L.t("Dim inactive windows", "Затемнять неактивные окна")
            checked: page.a.dim_inactive
            onToggled: (v) => backend.setValue("appearance.dim_inactive", v)
        }
    }

    GlassCard {
        title: L.t("Blur and shadows", "Blur и тени")
        BigSwitch {
            label: L.t("Background blur", "Размытие фона (blur)")
            description: L.t("Frosted glass behind translucent windows and panels", "Стекло за полупрозрачными окнами и панелями")
            checked: page.a.blur_enabled
            onToggled: (v) => backend.setValue("appearance.blur_enabled", v)
        }
        Grid2 {
            LabeledSlider { label: L.t("Blur radius", "Радиус blur"); from: 1; to: 20; value: page.a.blur_size; enabledState: page.a.blur_enabled
                            onMoved: (v) => backend.setValue("appearance.blur_size", v) }
            LabeledSlider { label: L.t("Passes (strength)", "Проходы (интенсивность)"); from: 1; to: 6; value: page.a.blur_passes; enabledState: page.a.blur_enabled
                            onMoved: (v) => backend.setValue("appearance.blur_passes", v) }
        }
        BigSwitch {
            label: L.t("Window shadows", "Тени окон")
            checked: page.a.shadow_enabled
            onToggled: (v) => backend.setValue("appearance.shadow_enabled", v)
        }
        Grid2 {
            LabeledSlider { label: L.t("Shadow size", "Размер тени"); from: 0; to: 60; suffix: " px"; value: page.a.shadow_range; enabledState: page.a.shadow_enabled
                            onMoved: (v) => backend.setValue("appearance.shadow_range", v) }
            LabeledSlider { label: L.t("Shadow opacity", "Плотность тени"); from: 0; to: 1; stepSize: 0.01; decimals: 2; value: page.a.shadow_opacity; enabledState: page.a.shadow_enabled
                            onMoved: (v) => backend.setValue("appearance.shadow_opacity", v) }
        }
    }

    GlassCard {
        title: L.t("Wallpaper", "Обои")
        subtitle: L.t("This theme's wallpaper. The gallery and one-click switching are in “Wallpapers”.", "Обои этой темы. Галерея и смена в один клик — в разделе «Обои».")
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Field {
                Layout.fillWidth: true
                value: Style.t.wallpaper.path
                placeholderText: L.t("Path to an image (empty: wallpaper is left alone)", "Путь к картинке (пусто — обои не меняются)")
                valid: !text || backend.fileExists(text)
                onCommitted: (v) => backend.setValue("wallpaper.path", v)
            }
            AppButton { text: L.t("Choose…", "Выбрать…"); onClicked: wpDialog.open() }
            AppButton { icon: "✕"; tip: L.t("Don't change the wallpaper", "Не менять обои"); onClicked: backend.setValue("wallpaper.path", "") }
        }
        ChoiceChips {
            label: L.t("Transition", "Переход")
            model: ["grow", "wipe", "fade", "wave", "outer", "simple"]
            current: Style.t.wallpaper.transition
            onPicked: (v) => backend.setValue("wallpaper.transition", v)
        }
        FileDialog {
            id: wpDialog
            title: L.t("Choose a wallpaper", "Выбери обои")
            nameFilters: [L.t("Images (*.png *.jpg *.jpeg *.webp *.gif)", "Изображения (*.png *.jpg *.jpeg *.webp *.gif)")]
            onAccepted: backend.setWallpaper(selectedFile)
        }
    }

    GlassCard {
        title: L.t("GTK, icons, cursor, Kvantum", "GTK, иконки, курсор, Kvantum")
        subtitle: L.t("Empty field: keep what you have now. Names as in /usr/share/themes, /usr/share/icons.", "Пустое поле — оставить как у тебя сейчас. Имена — как в /usr/share/themes, /usr/share/icons.")
        Grid2 {
            rowSpacing: 12
            ColumnLayout { spacing: 6; Text { text: L.t("GTK theme", "GTK-тема"); color: Style.sub; font.pixelSize: 12 }
                Field { Layout.fillWidth: true; value: page.g.theme; placeholderText: L.t("e.g. adw-gtk3-dark", "например, adw-gtk3-dark")
                        onCommitted: (v) => backend.setValue("gtk.theme", v) } }
            ColumnLayout { spacing: 6; Text { text: L.t("Icons", "Иконки"); color: Style.sub; font.pixelSize: 12 }
                Field { Layout.fillWidth: true; value: page.g.icon_theme; placeholderText: L.t("e.g. Papirus-Dark", "например, Papirus-Dark")
                        onCommitted: (v) => backend.setValue("gtk.icon_theme", v) } }
            ColumnLayout { spacing: 6; Text { text: L.t("Cursor", "Курсор"); color: Style.sub; font.pixelSize: 12 }
                Field { Layout.fillWidth: true; value: page.g.cursor_theme; placeholderText: L.t("e.g. Bibata-Modern-Ice", "например, Bibata-Modern-Ice")
                        onCommitted: (v) => backend.setValue("gtk.cursor_theme", v) } }
            ColumnLayout { spacing: 6; Text { text: "Kvantum (Qt)"; color: Style.sub; font.pixelSize: 12 }
                Field { Layout.fillWidth: true; value: Style.t.kvantum.theme; placeholderText: L.t("e.g. KvGnomeDark", "например, KvGnomeDark")
                        onCommitted: (v) => backend.setValue("kvantum.theme", v) } }
        }
        LabeledSlider { label: L.t("Cursor size", "Размер курсора"); from: 8; to: 96; suffix: " px"; value: page.g.cursor_size
                        onMoved: (v) => backend.setValue("gtk.cursor_size", v) }
    }
}
