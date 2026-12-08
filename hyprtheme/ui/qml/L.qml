pragma Singleton
import QtQuick

// Interface language. Every visible string is written as L.t("English", "Русский"):
// bindings that call it re-evaluate when the language changes.
QtObject {
    readonly property string lang: backend.language
    readonly property bool ru: lang === "ru"

    function t(en, ru) { return lang === "ru" ? ru : en }

    // Russian plural: plural(n, "картинка", "картинки", "картинок")
    function plural(n, one, few, many) {
        var a = n % 10, b = n % 100
        if (a === 1 && b !== 11) return one
        if (a >= 2 && a <= 4 && (b < 12 || b > 14)) return few
        return many
    }
}
