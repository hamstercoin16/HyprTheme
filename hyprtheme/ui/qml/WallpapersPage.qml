import QtQuick
import QtQuick.Dialogs
import QtQuick.Effects
import QtQuick.Layouts

// Wallpaper gallery: one click puts an image on the desktop right away.
Page {
    id: page
    title: "Обои"
    subtitle: "Клик по картинке сразу ставит её на рабочий стол, без «Применить» и без снимков конфигов. Выбранные обои запоминаются в теме и возвращаются после перезагрузки."

    readonly property bool fx: GraphicsInfo.api !== GraphicsInfo.Software
    readonly property string current: backend.currentWallpaper
    property string folder: ""      // "" = all folders
    property int shown: 120         // tiles rendered; grows with "Показать ещё"

    onVisibleChanged: if (visible) backend.refreshWallpapers()
    Component.onCompleted: if (visible) backend.refreshWallpapers()

    function dirOf(p) { return p.substring(0, p.lastIndexOf("/")) }
    function baseName(p) { return p.substring(p.lastIndexOf("/") + 1) }

    readonly property var folders: {
        var seen = {}, out = []
        var list = backend.wallpapers
        for (var i = 0; i < list.length; i++) {
            var d = dirOf(list[i].path)
            if (!seen[d]) { seen[d] = true; out.push(d) }
        }
        return out
    }
    readonly property var filtered: {
        if (folder === "") return backend.wallpapers
        return backend.wallpapers.filter(function(w) { return page.dirOf(w.path) === page.folder })
    }
    onFolderChanged: shown = 120

    // Image with rounded corners (plain rectangle crop on the software renderer).
    component RoundImage: Item {
        id: ri
        property string path: ""
        property int radius: 12
        property int decode: 480
        readonly property int status: img.status
        Image {
            id: img
            anchors.fill: parent
            source: ri.path ? "file://" + ri.path : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            sourceSize.width: ri.decode
            visible: !page.fx
        }
        Rectangle {
            id: mask
            anchors.fill: parent
            radius: ri.radius
            visible: false
            layer.enabled: page.fx
            layer.smooth: true
        }
        MultiEffect {
            visible: page.fx
            anchors.fill: parent
            source: img
            maskEnabled: true
            maskSource: mask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }
    }

    // ------------------------------------------------------------ current
    GlassCard {
        title: "Сейчас на рабочем столе"
        subtitle: backend.wallpaperBackend
                  ? "Ставятся через " + backend.wallpaperBackend + "."
                  : "Не найден ни awww, ни swww, ни hyprpaper — установи один из них (например, sudo pacman -S awww)."

        GridLayout {
            Layout.fillWidth: true
            columns: page.width > 600 ? 2 : 1
            columnSpacing: 20
            rowSpacing: 14

            Rectangle {
                Layout.preferredWidth: page.width > 600 ? Math.min(420, page.width * 0.45) : Math.min(460, page.width - 56)
                Layout.preferredHeight: Layout.preferredWidth * 9 / 16
                radius: 14
                color: Qt.rgba(0, 0, 0, 0.3)
                border.color: Style.stroke
                RoundImage {
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: 13
                    decode: 900
                    path: backend.fileExists(page.current) ? page.current : ""
                }
                Text {
                    anchors.centerIn: parent
                    visible: !backend.fileExists(page.current)
                    text: "Обои ещё не выбраны"
                    color: Style.faint
                    font.pixelSize: 13
                }
                Rectangle { // busy veil
                    anchors.fill: parent
                    radius: 14
                    color: Qt.rgba(0, 0, 0, 0.45)
                    visible: opacity > 0
                    opacity: backend.wallpaperBusy ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                    Text { anchors.centerIn: parent; text: "Ставлю…"; color: Style.text; font.pixelSize: 14 }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                spacing: 12
                Text {
                    Layout.fillWidth: true
                    text: page.current ? page.baseName(page.current) : "—"
                    color: Style.text
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                    elide: Text.ElideMiddle
                }
                Text {
                    Layout.fillWidth: true
                    visible: page.current !== ""
                    text: page.dirOf(page.current)
                    color: Style.faint
                    font.pixelSize: 12
                    elide: Text.ElideMiddle
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: 8
                    AppButton {
                        kind: "primary"; icon: "🎲"; text: "Случайные"
                        enabledState: backend.wallpapers.length > 1 && backend.wallpaperBackend !== ""
                        busy: backend.wallpaperBusy
                        tip: "Случайная картинка из папок ниже"
                        onClicked: backend.randomWallpaper()
                    }
                    AppButton {
                        icon: "✨"; text: "Подобрать обои"
                        tip: "Найти в Pinterest обои под цвет темы и любимые темы"
                        onClicked: pickDialog.open()
                    }
                    AppButton { icon: "📂"; text: "Файл…"; onClicked: fileDialog.open() }
                    AppButton { icon: "⟳"; tip: "Пересканировать папки"; onClicked: backend.refreshWallpapers() }
                }
                ChoiceChips {
                    visible: backend.wallpaperBackend !== "hyprpaper"
                    label: "Переход"
                    model: ["grow", "wipe", "fade", "wave", "outer", "simple"]
                    current: Style.t.wallpaper.transition
                    onPicked: (v) => backend.setValue("wallpaper.transition", v)
                }
            }
        }
    }

    // ------------------------------------------------------------ gallery
    GlassCard {
        id: gallery
        title: "Галерея"
        subtitle: page.filtered.length + " " + (page.filtered.length % 10 === 1 && page.filtered.length % 100 !== 11 ? "картинка"
                  : [2, 3, 4].indexOf(page.filtered.length % 10) >= 0 && [12, 13, 14].indexOf(page.filtered.length % 100) < 0
                  ? "картинки" : "картинок")

        ChoiceChips {
            visible: page.folders.length > 1
            model: [""].concat(page.folders)
            labels: {
                var m = { "": "Все" }
                for (var i = 0; i < page.folders.length; i++) m[page.folders[i]] = page.baseName(page.folders[i])
                return m
            }
            current: page.folder
            onPicked: (v) => page.folder = v
        }

        Text {
            visible: page.filtered.length === 0
            Layout.fillWidth: true
            text: "Здесь пока пусто. Добавь папку с картинками ниже или выбери файл кнопкой «Файл…»."
            color: Style.sub
            font.pixelSize: 13
            wrapMode: Text.WordWrap
        }

        Flow {
            id: grid
            Layout.fillWidth: true
            spacing: 12
            readonly property int cols: Math.max(2, Math.floor((width + spacing) / (210 + spacing)))
            readonly property real tileW: Math.floor((width - spacing * (cols - 1)) / cols)

            Repeater {
                model: page.filtered.slice(0, page.shown)
                Rectangle {
                    id: tile
                    required property var modelData
                    readonly property bool on: modelData.path === page.current
                    width: grid.tileW
                    height: Math.round(width * 9 / 16)
                    radius: 14
                    color: Qt.rgba(0, 0, 0, 0.3)
                    border.width: on ? 2 : 1
                    border.color: on ? Style.accent : tm.containsMouse ? Style.strokeHi : Style.stroke
                    scale: tm.pressed ? 0.97 : tm.containsMouse ? 1.02 : 1
                    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                    z: tm.containsMouse ? 1 : 0

                    RoundImage {
                        id: thumb
                        anchors.fill: parent
                        anchors.margins: tile.on ? 3 : 1
                        radius: 12
                        path: tile.modelData.path
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: thumb.status === Image.Loading || thumb.status === Image.Error
                        text: thumb.status === Image.Error ? "не открывается" : "…"
                        color: Style.faint
                        font.pixelSize: 12
                    }
                    Rectangle { // name on hover
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 6 }
                        height: 24
                        radius: 8
                        color: Qt.rgba(0, 0, 0, 0.6)
                        opacity: tm.containsMouse ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 120 } }
                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: 8; anchors.rightMargin: 8
                            verticalAlignment: Text.AlignVCenter
                            text: tile.modelData.name
                            color: Style.text
                            font.pixelSize: 11
                            elide: Text.ElideMiddle
                        }
                    }
                    Rectangle { // current badge
                        visible: tile.on
                        anchors { top: parent.top; right: parent.right; margins: 8 }
                        width: 24; height: 24; radius: 12
                        color: Style.accent
                        Text { anchors.centerIn: parent; text: "✓"; color: Style.textOn(Style.accent); font.pixelSize: 13; font.weight: Font.Bold }
                    }
                    MouseArea {
                        id: tm
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (!tile.on) backend.applyWallpaper(tile.modelData.path)
                    }
                }
            }
        }

        AppButton {
            visible: page.filtered.length > page.shown
            Layout.alignment: Qt.AlignHCenter
            text: "Показать ещё (" + (page.filtered.length - page.shown) + ")"
            onClicked: page.shown += 120
        }
    }

    // ------------------------------------------------------------ folders
    GlassCard {
        title: "Папки с обоями"
        subtitle: "Ищется во вложенных папках тоже. Скрытые папки и Screenshots пропускаются."

        Repeater {
            model: backend.wallpaperDirs
            RowLayout {
                required property string modelData
                Layout.fillWidth: true
                spacing: 10
                Text { text: "📁"; font.pixelSize: 14 }
                Text {
                    Layout.fillWidth: true
                    text: modelData
                    color: Style.text
                    font.pixelSize: 13
                    elide: Text.ElideMiddle
                }
                AppButton { icon: "✕"; tip: "Убрать папку из списка (файлы не удаляются)"; onClicked: backend.removeWallpaperDir(modelData) }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            AppButton { icon: "＋"; text: "Добавить папку…"; onClicked: folderDialog.open() }
            Item { Layout.fillWidth: true }
        }
    }

    WallpaperPickDialog { id: pickDialog }

    FileDialog {
        id: fileDialog
        title: "Выбери обои"
        nameFilters: ["Изображения (*.png *.jpg *.jpeg *.webp *.gif *.bmp *.avif)"]
        onAccepted: backend.applyWallpaper(selectedFile)
    }
    FolderDialog {
        id: folderDialog
        title: "Папка с обоями"
        onAccepted: backend.addWallpaperDir(selectedFolder)
    }
}
