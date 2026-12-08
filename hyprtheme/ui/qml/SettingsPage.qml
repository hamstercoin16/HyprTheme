import QtQuick
import QtQuick.Layouts

// App settings. For now only the interface language.
Page {
    id: page
    title: L.t("Settings", "Настройки")
    subtitle: L.t("Settings of HyprTheme itself. They don't affect your theme or configs.",
                  "Настройки самого HyprTheme. На тему и конфиги не влияют.")

    GlassCard {
        title: L.t("Language", "Язык")
        subtitle: L.t("Interface language. Switches at once and is remembered.",
                      "Язык интерфейса. Меняется сразу и запоминается.")
        ChoiceChips {
            model: ["en", "ru"]
            labels: ({ en: "English", ru: "Русский" })
            current: backend.language
            onPicked: (v) => backend.language = v
        }
    }
}
