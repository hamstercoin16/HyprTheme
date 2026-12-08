import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Effects
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 1480
    height: 920
    minimumWidth: 820
    minimumHeight: 560
    visible: true
    title: "HyprTheme"
    color: Style.bg

    readonly property bool compactNav: width < 1180
    readonly property bool sidePreview: width >= 1280
    property int pageIndex: 0
    // The Pinterest browser needs the width more than the preview does.
    readonly property bool browserPage: pageIndex === pageOf("pinterest")

    // [glyph, key]; the label comes from navLabel(). Settings is not in this
    // list: it sits at the bottom of the sidebar and is the last page.
    readonly property var navItems: [
        ["◐", "color"], ["Aa", "type"], ["▢", "look"], ["▦", "walls"], ["P", "pinterest"], ["≋", "anim"],
        ["★", "presets"], ["⧉", "integrations"], ["↺", "history"]
    ]
    readonly property int settingsIndex: navItems.length

    function navLabel(key) {
        switch (key) {
        case "color": return L.t("Color Studio", "Цвета")
        case "type": return L.t("Typography", "Шрифты")
        case "look": return L.t("Appearance", "Оформление")
        case "walls": return L.t("Wallpapers", "Обои")
        case "pinterest": return "Pinterest"
        case "anim": return L.t("Animations", "Анимации")
        case "presets": return L.t("Presets", "Пресеты")
        case "integrations": return L.t("Integrations", "Интеграции")
        case "history": return L.t("History", "История")
        case "settings": return L.t("Settings", "Настройки")
        }
        return key
    }
    function pageOf(key) {
        for (var i = 0; i < navItems.length; i++) if (navItems[i][1] === key) return i
        return -1
    }

    // One sidebar entry.
    component NavButton: Rectangle {
        id: nb
        property string glyph: ""
        property string label: ""
        property int page: 0
        readonly property bool on: page === win.pageIndex
        Layout.fillWidth: true
        height: 44
        radius: 14
        color: on ? Style.alpha(Style.accent, 0.16) : nm.containsMouse ? Style.glassHi : "transparent"
        Behavior on color { ColorAnimation { duration: Style.fast } }
        Rectangle { // active indicator
            width: 4; height: nb.on ? 22 : 0; radius: 2
            anchors.verticalCenter: parent.verticalCenter
            x: 2
            color: Style.accent
            Behavior on height { NumberAnimation { duration: Style.med; easing.type: Easing.OutBack } }
        }
        Text {
            x: win.compactNav ? (parent.width - width) / 2 : 16
            anchors.verticalCenter: parent.verticalCenter
            text: nb.glyph
            width: 22
            horizontalAlignment: Text.AlignHCenter
            color: nb.on ? Style.accent : Style.sub
            font.pixelSize: 16
            font.weight: Font.Bold
        }
        Text {
            visible: !win.compactNav
            x: 50
            anchors.verticalCenter: parent.verticalCenter
            text: nb.label
            color: nb.on ? Style.text : Style.sub
            font.pixelSize: 14
            font.weight: nb.on ? Font.DemiBold : Font.Normal
        }
        MouseArea {
            id: nm
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: win.pageIndex = nb.page
        }
        Tip { text: nb.label; show: win.compactNav && nm.containsMouse }
    }

    onClosing: backend.shutdown()

    // "Подобрать обои" on the wallpapers page: show the search in the Pinterest
    // tab, or in the system browser when Qt WebEngine is missing.
    Connections {
        target: backend
        function onPinterestOpen(url) {
            if (!webEngineAvailable) { Qt.openUrlExternally(url); return }
            win.pageIndex = win.pageOf("pinterest")
            pinterestPage.search(url)
        }
    }

    // ------------------------------------------------------------ backdrop
    Item {
        anchors.fill: parent
        visible: GraphicsInfo.api !== GraphicsInfo.Software
        layer.enabled: visible
        layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 64; saturation: 0.1 }
        Rectangle {
            id: blobA
            width: win.width * 0.55; height: width; radius: width / 2
            color: Style.accent; opacity: 0.16
            x: -width * 0.2; y: win.height * 0.45
            SequentialAnimation on x {
                loops: Animation.Infinite
                NumberAnimation { to: win.width * 0.05; duration: 14000; easing.type: Easing.InOutSine }
                NumberAnimation { to: -blobA.width * 0.2; duration: 14000; easing.type: Easing.InOutSine }
            }
        }
        Rectangle {
            id: blobB
            width: win.width * 0.45; height: width; radius: width / 2
            color: Style.accent2; opacity: 0.13
            x: win.width * 0.6; y: -height * 0.3
            SequentialAnimation on y {
                loops: Animation.Infinite
                NumberAnimation { to: -blobB.height * 0.1; duration: 17000; easing.type: Easing.InOutSine }
                NumberAnimation { to: -blobB.height * 0.3; duration: 17000; easing.type: Easing.InOutSine }
            }
        }
    }

    // ------------------------------------------------------------ layout
    RowLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 14

        // ---- sidebar
        Rectangle {
            Layout.fillHeight: true
            Layout.preferredWidth: win.compactNav ? 72 : 224
            Behavior on Layout.preferredWidth { NumberAnimation { duration: Style.med; easing.type: Easing.OutCubic } }
            radius: 22
            color: Style.glass
            border.color: Style.stroke
            clip: true

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 6

                RowLayout { // logo
                    Layout.bottomMargin: 18
                    Layout.topMargin: 6
                    spacing: 10
                    Image { source: "icon.svg"; sourceSize.width: 40; sourceSize.height: 40; Layout.leftMargin: 4 }
                    ColumnLayout {
                        visible: !win.compactNav
                        spacing: 0
                        Text { text: "HyprTheme"; color: Style.text; font.pixelSize: 17; font.weight: Font.Bold }
                        Text { text: L.t("theme studio", "студия тем"); color: Style.faint; font.pixelSize: 11 }
                    }
                }

                Repeater {
                    model: win.navItems
                    NavButton {
                        required property var modelData
                        required property int index
                        glyph: modelData[0]
                        label: win.navLabel(modelData[1])
                        page: index
                    }
                }

                Item { Layout.fillHeight: true }

                NavButton {
                    glyph: "⚙"
                    label: win.navLabel("settings")
                    page: win.settingsIndex
                }

                Rectangle { // applied-theme badge
                    Layout.fillWidth: true
                    visible: !win.compactNav
                    implicitHeight: 64
                    radius: 14
                    color: Qt.rgba(0, 0, 0, 0.22)
                    border.color: Style.stroke
                    Column {
                        anchors.fill: parent; anchors.margins: 12
                        spacing: 4
                        Text { text: L.t("Applied now", "Сейчас в системе"); color: Style.faint; font.pixelSize: 11 }
                        Text {
                            width: parent.width
                            text: backend.appliedName || L.t("your own configs", "твои конфиги")
                            color: Style.text; font.pixelSize: 13; font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }

        // ---- main column
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 14

            // top bar
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 64
                radius: 22
                color: Style.glass
                border.color: Style.stroke

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14; anchors.rightMargin: 12
                    spacing: 10

                    Field {
                        id: nameField
                        Layout.preferredWidth: 230
                        Layout.fillWidth: win.width < 1000
                        value: Style.t.name
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                        onCommitted: (v) => { if (v.trim() && v !== Style.t.name) backend.setValue("name", v.trim()) }
                    }
                    Rectangle { // unsaved badge
                        visible: backend.dirty
                        implicitWidth: dl.implicitWidth + 20; implicitHeight: 26; radius: 13
                        color: Style.alpha(Style.accent, 0.15)
                        Text { id: dl; anchors.centerIn: parent; text: L.t("● modified", "● изменено"); color: Style.accent; font.pixelSize: 11 }
                    }
                    Item { Layout.fillWidth: true }

                    AppButton { icon: "↶"; tip: L.t("Undo edit (Ctrl+Z)", "Отменить правку (Ctrl+Z)"); enabledState: backend.canUndoEdit; onClicked: backend.undoEdit() }
                    AppButton { icon: "↷"; tip: L.t("Redo (Ctrl+Shift+Z)", "Повторить (Ctrl+Shift+Z)"); enabledState: backend.canRedoEdit; onClicked: backend.redoEdit() }
                    AppButton {
                        visible: !win.sidePreview
                        icon: "◫"; text: win.width > 1000 ? L.t("Preview", "Превью") : ""
                        onClicked: previewDrawer.open()
                    }
                    Rectangle { width: 1; height: 28; color: Style.stroke }
                    BigSwitch {
                        compact: true
                        label: "Live"
                        checked: backend.liveMode
                        onToggled: (v) => backend.liveMode = v
                        MouseArea { id: lh; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }
                        Tip { text: L.t("Show borders, gaps, blur and animations right on the desktop, without writing files", "Показывать рамки, отступы, blur и анимации прямо на рабочем столе, без записи файлов"); show: lh.containsMouse }
                    }
                    AppButton {
                        icon: "💾"
                        text: win.width > 1100 ? L.t("Save", "Сохранить") : ""
                        tip: L.t("Save theme (Ctrl+S)", "Сохранить тему (Ctrl+S)")
                        onClicked: win.save()
                    }
                    AppButton {
                        kind: "primary"
                        icon: "✓"
                        text: L.t("Apply", "Применить")
                        busy: backend.busy
                        tip: L.t("Write the configs and update the system (Ctrl+Enter)", "Записать конфиги и обновить систему (Ctrl+Enter)")
                        onClicked: backend.apply()
                    }
                }
            }

            RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 14

            // pages
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                StackLayout {
                    id: stack
                    anchors.fill: parent
                    currentIndex: win.pageIndex
                    onCurrentIndexChanged: pageFade.restart()
                    ColorPage {}
                    TypographyPage {}
                    AppearancePage {}
                    WallpapersPage {}
                    PinterestPage { id: pinterestPage }
                    AnimationsPage {}
                    PresetsPage { onSaveRequested: saveDialog.open() }
                    IntegrationsPage {}
                    HistoryPage {}
                    SettingsPage {}
                }
                ParallelAnimation {
                    id: pageFade
                    NumberAnimation { target: stack; property: "opacity"; from: 0; to: 1; duration: 220 }
                    NumberAnimation { target: stack; property: "anchors.topMargin"; from: 14; to: 0; duration: 260; easing.type: Easing.OutCubic }
                }
            }

            // ---- live preview (side)
            Rectangle {
                visible: win.sidePreview && !win.browserPage
                Layout.fillHeight: true
                Layout.preferredWidth: Math.min(640, win.width * 0.4)
                radius: 22
                color: Style.glass
                border.color: Style.stroke
                PreviewPanel { anchors.fill: parent; anchors.margins: 14 }
            }
            }
        }
    }

    // ------------------------------------------------------------ preview drawer (narrow windows)
    Drawer {
        id: previewDrawer
        edge: Qt.RightEdge
        width: Math.min(win.width * 0.9, 760)
        height: win.height
        background: Rectangle { color: "#10121a"; border.color: Style.stroke }
        PreviewPanel { anchors.fill: parent; anchors.margins: 16 }
    }

    // ------------------------------------------------------------ save
    function save() {
        if (backend.themeId.indexOf("user:") === 0) backend.saveTheme("")
        else saveDialog.open()
    }
    ModalDialog {
        id: saveDialog
        title: L.t("Save theme", "Сохранить тему")
        message: L.t("Leave it empty and the theme will be called “" + backend.nextAutoName() + "”.",
                     "Оставь поле пустым — тема получит имя «" + backend.nextAutoName() + "».")
        withInput: true
        inputValue: ""
        placeholder: { L.lang; return backend.nextAutoName() }
        okText: L.t("Save", "Сохранить")
        onAccepted: (v) => backend.saveTheme(v.trim())
    }

    // ------------------------------------------------------------ shortcuts
    Shortcut { sequences: [StandardKey.Undo]; onActivated: backend.undoEdit() }
    Shortcut { sequences: [StandardKey.Redo, "Ctrl+Y"]; onActivated: backend.redoEdit() }
    Shortcut { sequences: [StandardKey.Save]; onActivated: win.save() }
    Shortcut { sequences: ["Ctrl+Return", "Ctrl+Enter"]; onActivated: backend.apply() }
    Shortcut { sequences: ["Ctrl+Shift+S"]; onActivated: saveDialog.open() }
    Repeater {
        model: win.navItems.length
        Item { Shortcut { sequence: "Ctrl+" + (index + 1); onActivated: win.pageIndex = index } }
    }

    // ------------------------------------------------------------ toasts
    ListModel { id: toasts }
    Connections {
        target: backend
        function onToast(msg, kind) {
            toasts.append({ msg: msg, kind: kind })
            if (toasts.count > 4) toasts.remove(0)
        }
    }
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 28
        spacing: 8
        z: 100
        Repeater {
            model: toasts
            Rectangle {
                id: toast
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(win.width - 80, tt.implicitWidth + 52)
                height: tt.implicitHeight + 22
                radius: 16
                color: "#1a1c27"
                border.color: kind === "error" ? Style.danger : kind === "ok" ? Style.alpha(Style.ok, 0.6) : Style.strokeHi
                opacity: 0
                Component.onCompleted: appear.start()
                NumberAnimation on opacity { id: appear; running: false; to: 1; duration: 180 }
                Text {
                    id: tt
                    anchors.verticalCenter: parent.verticalCenter
                    x: 18
                    width: Math.min(implicitWidth, win.width - 130)
                    text: (kind === "error" ? "✕  " : kind === "ok" ? "✓  " : "•  ") + msg
                    color: kind === "error" ? Style.danger : Style.text
                    font.pixelSize: 13
                    wrapMode: Text.WordWrap
                }
                Timer {
                    running: true
                    interval: kind === "error" ? 7000 : 3200
                    onTriggered: { var i = index; if (i >= 0 && i < toasts.count) toasts.remove(i) }
                }
                MouseArea { anchors.fill: parent; onClicked: toasts.remove(index) }
            }
        }
    }
}
