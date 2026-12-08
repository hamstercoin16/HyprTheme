import QtQuick
import QtQuick.Layouts

// Pinterest tab. The browser lives in PinterestBrowser.qml and is loaded on
// the first visit only, so Chromium does not start with the app. Without
// qt6-webengine the tab explains how to get it.
Item {
    id: page
    property bool opened: false
    onVisibleChanged: if (visible) opened = true

    readonly property bool failed: !webEngineAvailable || browser.status === Loader.Error
    property string pendingUrl: ""

    // Open *url* in the embedded browser (loading it first if needed).
    function search(url) {
        opened = true
        if (browser.item) browser.item.go(url)
        else pendingUrl = url
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 4
        anchors.rightMargin: 12
        anchors.topMargin: 4
        spacing: 4

        Text { text: "Pinterest"; color: Style.text; font.pixelSize: 26; font.weight: Font.Bold }
        Text {
            Layout.fillWidth: true
            text: "Настоящий Pinterest: войди в аккаунт, листай ленту и доски. Правый клик по картинке → «Поставить на обои» или «В библиотеку». Картинки скачиваются в оригинальном размере в " + backend.pinterestDir.replace(/^\/home\/[^\/]+/, "~")
            color: Style.sub; font.pixelSize: 13; wrapMode: Text.WordWrap
        }
        Item { Layout.preferredHeight: 12 }

        Loader {
            id: browser
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !page.failed
            active: webEngineAvailable && page.opened
            source: "PinterestBrowser.qml"
            onLoaded: if (page.pendingUrl) { item.go(page.pendingUrl); page.pendingUrl = "" }
        }

        GlassCard {
            visible: page.failed
            title: "Нужен встроенный браузер"
            subtitle: "Вкладка использует Qt WebEngine, а он не установлен."
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 10
                Text {
                    Layout.fillWidth: true
                    text: "Установи пакет и перезапусти HyprTheme:"
                    color: Style.sub; font.pixelSize: 13; wrapMode: Text.WordWrap
                }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 40
                    radius: Style.radiusSm
                    color: Qt.rgba(0, 0, 0, 0.35)
                    border.color: Style.stroke
                    TextEdit {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        verticalAlignment: TextEdit.AlignVCenter
                        text: "sudo pacman -S qt6-webengine"
                        readOnly: true
                        selectByMouse: true
                        color: Style.text
                        font.family: "monospace"
                        font.pixelSize: 13
                    }
                }
            }
        }
        Item { visible: page.failed; Layout.fillHeight: true }
    }
}
