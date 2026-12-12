import QtQuick
import QtQuick.Effects

// Miniature desktop rendered from the draft theme: wallpaper, Waybar,
// a terminal, a GTK-style window, a launcher and a notification.
Item {
    id: pv
    clip: true

    property bool showMenu: true
    property bool showNotification: true

    readonly property var t: Style.t
    readonly property var c: t.colors
    readonly property var a: t.appearance
    readonly property var f: t.fonts
    readonly property var term: { t; return backend.terminalColors() }
    readonly property real k: Math.max(0.35, Math.min(width / 1000, height / 640))

    readonly property real gapsOut: a.gaps_out * k
    readonly property real gapsIn: a.gaps_in * k
    readonly property real barY: Math.max(4 * k, gapsOut * 0.5)
    readonly property real barH: 34 * k
    readonly property real top0: barY + barH + Math.max(gapsIn * 2, 6 * k)
    readonly property real areaW: width - gapsOut * 2
    readonly property real areaH: height - top0 - gapsOut
    readonly property bool wpExists: backend.fileExists(t.wallpaper.path)
    readonly property bool wpGif: /\.gif$/i.test(t.wallpaper.path || "")
    // Shader effects (blur, masks, shadows) need a GPU scene graph. With the
    // software renderer the preview falls back to plain shapes.
    readonly property bool fx: GraphicsInfo.api !== GraphicsInfo.Software

    // ------------------------------------------------------------ wallpaper
    Item {
        id: wall
        anchors.fill: parent

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.darker(pv.c.background, 1.3) }
                GradientStop { position: 1; color: pv.c.background }
            }
        }
        Item {
            id: blobs
            anchors.fill: parent
            visible: !pv.wpExists
            opacity: pv.fx ? 1 : 0.55
            layer.enabled: pv.fx
            layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 64 }
            Rectangle {
                width: pv.width * 0.55; height: width; radius: width / 2
                x: -width * 0.15; y: pv.height * 0.35
                color: pv.c.accent; opacity: 0.55
                Behavior on color { ColorAnimation { duration: 400 } }
            }
            Rectangle {
                width: pv.width * 0.5; height: width; radius: width / 2
                x: pv.width * 0.6; y: -height * 0.25
                color: pv.c.accent2; opacity: 0.5
                Behavior on color { ColorAnimation { duration: 400 } }
            }
            Rectangle {
                width: pv.width * 0.3; height: width; radius: width / 2
                x: pv.width * 0.55; y: pv.height * 0.7
                color: pv.c.success; opacity: 0.35
            }
        }
        Image {
            anchors.fill: parent
            visible: pv.wpExists && !pv.wpGif
            source: pv.wpExists && !pv.wpGif ? "file://" + pv.t.wallpaper.path : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: 1280
        }
        AnimatedImage { // GIF wallpapers move in the preview too
            anchors.fill: parent
            visible: pv.wpExists && pv.wpGif
            source: pv.wpExists && pv.wpGif ? "file://" + pv.t.wallpaper.path : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
            playing: visible && pv.visible
        }
    }

    // ------------------------------------------------------------ waybar
    component Pill: Rectangle {
        default property alias inner: pillRow.data
        height: pv.barH
        width: pillRow.implicitWidth + 18 * pv.k
        radius: Math.min(pv.a.rounding + 4, 24) * pv.k
        color: Qt.rgba(Qt.color(pv.c.background).r, Qt.color(pv.c.background).g,
                       Qt.color(pv.c.background).b, pv.a.panel_opacity)
        border.width: Math.max(1, pv.a.border_size / 2)
        border.color: Style.alpha(Qt.color(pv.c.accent), 0.25)
        Behavior on color { ColorAnimation { duration: 300 } }
        Row { id: pillRow; anchors.centerIn: parent; spacing: 8 * pv.k }
    }
    component BarText: Text {
        color: pv.c.text
        font.family: pv.f.ui
        font.pixelSize: Math.max(8, pv.f.ui_size * 1.15 * pv.k)
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    }

    Item {
        x: pv.gapsOut; y: pv.barY
        width: pv.areaW; height: pv.barH
        Pill {
            anchors.left: parent.left
            Repeater {
                model: 5
                Rectangle {
                    readonly property bool on: index === 0
                    width: (on ? 30 : 20) * pv.k; height: 20 * pv.k
                    radius: Math.max(2, Math.min(pv.a.rounding, 10)) * pv.k
                    anchors.verticalCenter: parent.verticalCenter
                    color: on ? pv.c.accent : index === 3 ? Style.alpha(Qt.color(pv.c.urgent), 0.9) : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: index + 1
                        color: parent.on || index === 3 ? pv.c.background : pv.c.subtext
                        font.pixelSize: Math.max(7, 11 * pv.k)
                        font.family: pv.f.ui
                        font.weight: Font.DemiBold
                    }
                }
            }
        }
        Pill {
            anchors.horizontalCenter: parent.horizontalCenter
            BarText { text: L.t("Mon Dec 7  ·  14:32", "Пн 7 дек  ·  14:32"); font.weight: Font.DemiBold }
        }
        Pill {
            anchors.right: parent.right
            BarText { text: "♪ 64%" }
            BarText { text: "⌁ wifi"; color: pv.c.accent }
            BarText { text: "▮ 82%"; color: pv.c.success }
            BarText { text: L.ru ? "RU" : "EN"; color: pv.c.subtext }
        }
    }

    // ------------------------------------------------------------ window frame
    component Win: Item {
        id: win
        property bool active: true
        property real contentAlpha: 1.0
        default property alias body: content.data
        readonly property real bw: pv.a.border_size * pv.k
        readonly property real r: pv.a.rounding * pv.k
        readonly property real winOpacity: active ? pv.a.active_opacity : pv.a.inactive_opacity

        layer.enabled: pv.fx && pv.a.shadow_enabled
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: "black"
            shadowOpacity: pv.a.shadow_opacity
            shadowBlur: Math.min(1, pv.a.shadow_range / 40)
            shadowVerticalOffset: 2
            autoPaddingEnabled: true
        }

        Rectangle { // software fallback shadow
            visible: !pv.fx && pv.a.shadow_enabled
            anchors.fill: parent
            anchors.margins: -pv.a.shadow_range * pv.k * 0.25
            anchors.topMargin: -pv.a.shadow_range * pv.k * 0.1
            radius: win.r + pv.a.shadow_range * pv.k * 0.25
            color: "black"
            opacity: pv.a.shadow_opacity * 0.45
        }
        Rectangle { // border
            anchors.fill: parent
            radius: win.r
            visible: win.bw > 0
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: win.active ? pv.c.border_active : pv.c.border_inactive }
                GradientStop {
                    position: 1
                    color: win.active && pv.a.gradient_border ? pv.c.accent2
                         : win.active ? pv.c.border_active : pv.c.border_inactive
                }
            }
        }
        Item {
            id: inner
            anchors.fill: parent
            anchors.margins: win.bw
            // rounded clip
            layer.enabled: pv.fx
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: maskRect
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }
            ShaderEffectSource { // what's behind the window
                id: behind
                anchors.fill: parent
                sourceItem: wall
                sourceRect: Qt.rect(win.x + win.bw, win.y + win.bw, inner.width, inner.height)
                visible: false
            }
            MultiEffect {
                visible: pv.fx
                anchors.fill: parent
                source: behind
                blurEnabled: pv.a.blur_enabled
                blur: 1.0
                blurMax: Math.min(64, pv.a.blur_size * pv.a.blur_passes * 3)
            }
            Rectangle { // window background
                anchors.fill: parent
                radius: pv.fx ? 0 : Math.max(0, win.r - win.bw)
                color: pv.c.background
                opacity: win.winOpacity * win.contentAlpha
            }
            Item {
                id: content
                anchors.fill: parent
                opacity: Math.min(1, win.winOpacity + 0.25)
            }
            Rectangle {
                anchors.fill: parent
                color: "black"
                opacity: !win.active && pv.a.dim_inactive ? 0.3 : 0
            }
        }
        Rectangle {
            id: maskRect
            anchors.fill: inner
            radius: Math.max(0, win.r - win.bw)
            visible: false
            layer.enabled: true
        }
    }

    // ------------------------------------------------------------ terminal
    Win {
        id: termWin
        active: true
        contentAlpha: pv.a.terminal_opacity
        x: pv.gapsOut; y: pv.top0
        width: (pv.areaW - pv.gapsIn * 2) * 0.52
        height: pv.areaH

        Column {
            anchors.fill: parent
            anchors.margins: 12 * pv.k
            spacing: 3 * pv.k
            property real fs: Math.max(7, pv.f.mono_size * pv.k)
            Repeater {
                model: [
                    "<font color='%2'>gasai@arch</font> <font color='%5'>~/HyprTheme</font> <font color='%a'>❯</font> fastfetch",
                    "<font color='%a'>        /\\</font>      <font color='%a'>OS</font>: Arch Linux x86_64",
                    "<font color='%a'>       /  \\</font>     <font color='%a'>WM</font>: Hyprland 0.57",
                    "<font color='%a'>      /\\   \\</font>    <font color='%a'>Theme</font>: " + pv.t.name,
                    "<font color='%a'>     /  __  \\</font>   <font color='%a'>Font</font>: " + pv.f.mono,
                    "",
                    "<font color='%2'>gasai@arch</font> <font color='%5'>~/HyprTheme</font> <font color='%a'>❯</font> git status",
                    "On branch <font color='%6'>main</font>",
                    "  <font color='%3'>modified:</font>   <font color='%1'>hyprtheme/core/engine.py</font>",
                    "  <font color='%3'>new file:</font>   <font color='%2'>hyprtheme/presets/nord.json</font>",
                    "",
                    "<font color='%2'>gasai@arch</font> <font color='%5'>~/HyprTheme</font> <font color='%a'>❯</font> <font color='%t'>▌</font>",
                ]
                Text {
                    textFormat: Text.StyledText
                    color: pv.c.text
                    font.family: pv.f.mono
                    font.pixelSize: parent.fs
                    text: modelData.replace(/ {2}/g, "&nbsp;&nbsp;").replace(/%a/g, pv.c.accent).replace(/%t/g, pv.c.text)
                                   .replace(/%(\d)/g, function(m, i) { return pv.term[+i] })
                }
            }
            Row {
                spacing: 3 * pv.k
                topPadding: 6 * pv.k
                Repeater {
                    model: 16
                    Rectangle {
                        width: 14 * pv.k; height: width
                        radius: 3 * pv.k
                        color: pv.term[index]
                    }
                }
            }
        }
    }

    // ------------------------------------------------------------ GTK window
    Win {
        id: appWin
        active: false
        x: termWin.x + termWin.width + pv.gapsIn * 2
        y: pv.top0
        width: pv.areaW - termWin.width - pv.gapsIn * 2
        height: pv.areaH

        Rectangle { // header bar
            id: hb
            width: parent.width; height: 38 * pv.k
            color: pv.c.surface
            Text {
                anchors.centerIn: parent
                text: L.t("Files", "Файлы")
                color: pv.c.text
                font.family: pv.f.ui
                font.pixelSize: Math.max(8, pv.f.ui_size * 1.1 * pv.k)
                font.weight: Math.min(900, pv.f.ui_weight + 200)
            }
            Row {
                anchors.right: parent.right; anchors.rightMargin: 10 * pv.k
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6 * pv.k
                Repeater {
                    model: [pv.c.warning, pv.c.success, pv.c.urgent]
                    Rectangle { width: 10 * pv.k; height: width; radius: width / 2; color: modelData }
                }
            }
        }
        Rectangle { // sidebar
            anchors.top: hb.bottom; anchors.bottom: parent.bottom
            width: parent.width * 0.34
            color: Qt.lighter(pv.c.background, 1.15)
            Column {
                anchors.fill: parent; anchors.margins: 8 * pv.k
                spacing: 4 * pv.k
                Repeater {
                    model: L.ru ? ["Домашняя", "Документы", "Загрузки", "Музыка", "Корзина"] : ["Home", "Documents", "Downloads", "Music", "Trash"]
                    Rectangle {
                        width: parent.width; height: 26 * pv.k
                        radius: Math.min(pv.a.rounding, 12) * pv.k * 0.7
                        color: index === 1 ? pv.c.accent : "transparent"
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            x: 8 * pv.k
                            text: modelData
                            color: index === 1 ? Style.textOn(Qt.color(pv.c.accent)) : pv.c.subtext
                            font.family: pv.f.ui
                            font.pixelSize: Math.max(7, pv.f.ui_size * pv.k)
                            font.weight: pv.f.ui_weight
                        }
                    }
                }
            }
        }
        Column { // file list + widgets
            x: parent.width * 0.34 + 12 * pv.k
            anchors.top: hb.bottom; anchors.topMargin: 10 * pv.k
            width: parent.width * 0.66 - 24 * pv.k
            spacing: 8 * pv.k
            Repeater {
                model: ["report.pdf", "wallpaper.png", "notes.md"]
                Rectangle {
                    width: parent.width; height: 28 * pv.k
                    radius: Math.min(pv.a.rounding, 12) * pv.k * 0.7
                    color: pv.c.surface
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        x: 10 * pv.k
                        text: modelData
                        color: pv.c.text
                        font.family: pv.f.ui
                        font.pixelSize: Math.max(7, pv.f.ui_size * pv.k)
                        font.weight: pv.f.ui_weight
                    }
                }
            }
            Row {
                spacing: 8 * pv.k
                topPadding: 4 * pv.k
                Rectangle {
                    width: 70 * pv.k; height: 26 * pv.k
                    radius: Math.min(pv.a.rounding, 13) * pv.k
                    color: pv.c.accent
                    Text { anchors.centerIn: parent; text: L.t("Open", "Открыть"); color: Style.textOn(Qt.color(pv.c.accent))
                           font.family: pv.f.ui; font.pixelSize: Math.max(7, pv.f.ui_size * 0.95 * pv.k); font.weight: Font.DemiBold }
                }
                Rectangle {
                    width: 40 * pv.k; height: 22 * pv.k; radius: height / 2
                    anchors.verticalCenter: parent.verticalCenter
                    color: pv.c.accent2
                    Rectangle { width: parent.height - 6 * pv.k; height: width; radius: width / 2
                                x: parent.width - width - 3 * pv.k; y: 3 * pv.k; color: "white" }
                }
                Rectangle {
                    width: 18 * pv.k; height: width; radius: 4 * pv.k
                    anchors.verticalCenter: parent.verticalCenter
                    color: pv.c.success
                    Text { anchors.centerIn: parent; text: "✓"; color: pv.c.background; font.pixelSize: Math.max(7, 12 * pv.k) }
                }
            }
            Rectangle { // progress
                width: parent.width; height: 6 * pv.k; radius: height / 2
                color: pv.c.overlay
                Rectangle { width: parent.width * 0.62; height: parent.height; radius: height / 2; color: pv.c.accent }
            }
        }
    }

    // ------------------------------------------------------------ launcher (rofi / wofi)
    Rectangle {
        id: menu
        visible: opacity > 0
        opacity: pv.showMenu ? 1 : 0
        scale: pv.showMenu ? 1 : 0.94
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        width: Math.min(pv.width * 0.46, 420 * pv.k)
        height: menuCol.implicitHeight + 28 * pv.k
        anchors.horizontalCenter: parent.horizontalCenter
        y: pv.top0 + pv.areaH * 0.18
        radius: pv.a.rounding * pv.k
        color: Qt.rgba(Qt.color(pv.c.background).r, Qt.color(pv.c.background).g,
                       Qt.color(pv.c.background).b, Math.max(0.75, pv.a.panel_opacity))
        border.width: pv.a.border_size * pv.k
        border.color: pv.c.border_active
        layer.enabled: pv.fx && pv.a.shadow_enabled
        layer.effect: MultiEffect { shadowEnabled: true; shadowOpacity: pv.a.shadow_opacity; shadowBlur: 0.8; autoPaddingEnabled: true }

        Column {
            id: menuCol
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 * pv.k }
            spacing: 6 * pv.k
            Rectangle {
                width: parent.width; height: 30 * pv.k
                radius: Math.max(0, pv.a.rounding - 4) * pv.k
                color: pv.c.surface
                Text { anchors.verticalCenter: parent.verticalCenter; x: 10 * pv.k
                       text: "<font color='" + pv.c.accent + "'>❯</font>  fire"; textFormat: Text.StyledText
                       color: pv.c.text; font.family: pv.f.ui; font.pixelSize: Math.max(7, pv.f.ui_size * 1.05 * pv.k) }
            }
            Repeater {
                model: ["Firefox", "Firewall Settings", "Files", "Font Viewer"]
                Rectangle {
                    width: parent.width; height: 26 * pv.k
                    radius: Math.max(0, pv.a.rounding - 4) * pv.k
                    color: index === 0 ? pv.c.accent : "transparent"
                    Text { anchors.verticalCenter: parent.verticalCenter; x: 10 * pv.k; text: modelData
                           color: index === 0 ? pv.c.background : pv.c.text
                           font.family: pv.f.ui; font.pixelSize: Math.max(7, pv.f.ui_size * pv.k); font.weight: pv.f.ui_weight }
                }
            }
        }
    }

    // ------------------------------------------------------------ notification
    Rectangle {
        visible: pv.showNotification
        anchors.right: parent.right
        anchors.rightMargin: pv.gapsOut + 14 * pv.k
        anchors.bottom: parent.bottom
        anchors.bottomMargin: pv.gapsOut + 14 * pv.k
        width: 230 * pv.k
        height: nCol.implicitHeight + 20 * pv.k
        radius: pv.a.rounding * pv.k
        color: pv.c.surface
        border.width: 1
        border.color: Style.alpha(Qt.color(pv.c.accent), 0.35)
        Rectangle { width: 4 * pv.k; height: parent.height - 2 * parent.radius; anchors.verticalCenter: parent.verticalCenter
                    x: 0; radius: 2; color: pv.c.accent }
        Column {
            id: nCol
            x: 14 * pv.k; y: 10 * pv.k
            width: parent.width - 24 * pv.k
            spacing: 3 * pv.k
            Text { text: "HyprTheme"; color: pv.c.accent; font.family: pv.f.ui; font.weight: Font.Bold
                   font.pixelSize: Math.max(7, pv.f.ui_size * 0.95 * pv.k) }
            Text { text: L.t("Theme “" + pv.t.name + "” is ready to apply", "Тема «" + pv.t.name + "» готова к применению"); color: pv.c.text; width: parent.width
                   wrapMode: Text.WordWrap; font.family: pv.f.ui; font.pixelSize: Math.max(7, pv.f.ui_size * 0.9 * pv.k) }
        }
    }
}
