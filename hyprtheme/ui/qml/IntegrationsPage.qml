import QtQuick
import QtQuick.Controls.Basic as QQC
import QtQuick.Layouts

Page {
    id: page
    title: L.t("Integrations", "Интеграции")
    subtitle: L.t("What HyprTheme configures. Programs that aren't installed are skipped automatically. Disabled ones are not touched at all.", "Что HyprTheme настраивает. Программы, которых нет в системе, пропускаются автоматически. Выключенные — не трогаются вообще.")

    readonly property var info: ({
        hyprland: L.t("Borders, gaps, rounding, opacity, blur, shadows, animations. Applied at once through hyprctl.", "Рамки, отступы, скругления, прозрачность, blur, тени, анимации. Применяется сразу через hyprctl."),
        waybar: L.t("Bar colours, font and rounding. Reloaded with a signal, no restart.", "Цвета, шрифт и скругления панели. Перезагружается сигналом без перезапуска."),
        kitty: L.t("Colours, 16 ANSI, font, opacity. Every kitty window updates at once.", "Цвета, 16 ANSI, шрифт, прозрачность. Все окна kitty обновляются сразу."),
        alacritty: L.t("Colours and font through import. Alacritty picks up changes by itself.", "Цвета и шрифт через import. Alacritty подхватывает изменения сам."),
        foot: L.t("Colours, 16 ANSI, font, opacity through include. Open windows are recoloured at once.", "Цвета, 16 ANSI, шрифт, прозрачность через include. Открытые окна перекрашиваются сразу."),
        ghostty: L.t("Colours, palette, font, opacity through config-file. Open windows are recoloured at once.", "Цвета, палитра, шрифт, прозрачность через config-file. Открытые окна перекрашиваются сразу."),
        wezterm: L.t("Writes the hyprtheme.lua module. In your own wezterm.lua add require(\"hyprtheme\")(config).", "Пишет модуль hyprtheme.lua. В своём wezterm.lua добавь require(\"hyprtheme\")(config)."),
        konsole: L.t("HyprTheme colour scheme and profile (made default if you have none).", "Цветовая схема и профиль HyprTheme (становится основным, если своего нет)."),
        terminal: L.t("Any other terminal (st, xterm, GNOME Terminal, xfce4-terminal…): colours through standard escape codes, in open windows and new shells.", "Любой другой терминал (st, xterm, GNOME Terminal, xfce4-terminal…): цвета через стандартные escape-коды, в открытых окнах и новых шеллах."),
        rofi: L.t("Launcher theme. Visible the next time it opens.", "Тема лаунчера. Видна при следующем открытии."),
        wofi: L.t("Launcher style. Visible the next time it opens.", "Стиль лаунчера. Виден при следующем открытии."),
        gtk: L.t("libadwaita/Adwaita colours, font, dark mode, icons and cursor (through gsettings).", "Цвета libadwaita/Adwaita, шрифт, тёмный режим, иконки и курсор (через gsettings)."),
        kvantum: L.t("Qt app theme, if set on the Appearance page.", "Тема Qt-приложений, если указана на странице «Оформление»."),
        wallpaper: L.t("Theme wallpaper through awww / swww / hyprpaper.", "Обои темы через awww / swww / hyprpaper.")
    })

    readonly property var apps: backend.integrations.filter(x => x.group !== "terminal")
    readonly property var terminals: backend.integrations.filter(x => x.group === "terminal")
    readonly property int termsFound: terminals.filter(x => x.available).length
    readonly property int termsOn: terminals.filter(x => x.available && x.enabled).length
    property bool termsOpen: false
    readonly property var termChoices: backend.terminalChoices
    readonly property var termCurrent: {
        const c = termChoices.filter(x => x.current)
        return c.length ? c[0] : null
    }

    component IntegrationRow: RowLayout {
        property var item
        spacing: 14
        Rectangle {
            width: 44; height: 44; radius: 14
            color: item.available ? Style.alpha(Style.accent, 0.18) : Style.glass
            Text { anchors.centerIn: parent; text: item.title.charAt(0); color: Style.accent
                   font.pixelSize: 20; font.weight: Font.Bold }
        }
        ColumnLayout {
            spacing: 2
            Layout.fillWidth: true
            Text { text: item.title; color: Style.text; font.pixelSize: 15; font.weight: Font.DemiBold }
            Text {
                text: item.available ? L.t("found", "найдено") : L.t("not installed, skipped", "не установлено — пропускается")
                color: item.available ? Style.ok : Style.faint
                font.pixelSize: 12
            }
        }
        BigSwitch {
            compact: true
            checked: item.enabled
            onToggled: (v) => backend.setIntegrationEnabled(item.name, v)
        }
    }

    // Terminals: one card, the arrow folds out every terminal integration.
    GlassCard {
        id: termCard
        RowLayout {
            Layout.fillWidth: true
            spacing: 14
            Rectangle {
                width: 44; height: 44; radius: 14
                color: Style.alpha(Style.accent, 0.18)
                Text { anchors.centerIn: parent; text: ">_"; color: Style.accent
                       font.pixelSize: 17; font.weight: Font.Bold; font.family: "monospace" }
            }
            ColumnLayout {
                spacing: 2
                Layout.fillWidth: true
                Text { text: L.t("Terminals", "Терминалы"); color: Style.text; font.pixelSize: 15; font.weight: Font.DemiBold }
                Text {
                    text: L.t("found %1 of %2 · enabled %3", "найдено %1 из %2 · включено %3")
                              .arg(page.termsFound).arg(page.terminals.length).arg(page.termsOn)
                    color: Style.sub; font.pixelSize: 12
                }
            }
            Rectangle { // default system terminal picker
                id: termPick
                implicitHeight: 36
                implicitWidth: pickRow.implicitWidth + 24
                radius: 12
                color: termMenu.visible ? Style.alpha(Style.accent, 0.22) : Style.glass
                border.color: termMenu.visible ? Style.accent : Style.stroke
                Behavior on color { ColorAnimation { duration: Style.fast } }
                Row {
                    id: pickRow
                    anchors.centerIn: parent
                    spacing: 8
                    Text {
                        text: L.t("System:", "Системный:")
                        color: Style.sub; font.pixelSize: 12
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: page.termCurrent ? page.termCurrent.title : L.t("not set", "не задан")
                        color: Style.text; font.pixelSize: 13; font.weight: Font.DemiBold
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: "▾"; color: Style.sub; font.pixelSize: 12
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                QQC.Popup {
                    id: termMenu
                    y: parent.height + 6
                    x: parent.width - width
                    width: Math.max(parent.width, 220)
                    padding: 6
                    background: Rectangle {
                        color: "#14161f"; radius: 12
                        border.color: Style.strokeHi
                    }
                    contentItem: Column {
                        spacing: 2
                        Text {
                            width: parent.width
                            leftPadding: 10; topPadding: 4; bottomPadding: 6
                            text: L.t("Opens on SUPER+Q and from apps", "Открывается по SUPER+Q и из приложений")
                            color: Style.faint; font.pixelSize: 11
                            wrapMode: Text.WordWrap
                        }
                        Repeater {
                            model: page.termChoices
                            Rectangle {
                                width: termMenu.availableWidth
                                height: 34; radius: 8
                                color: modelData.current ? Style.alpha(Style.accent, 0.2)
                                       : (optArea.containsMouse && modelData.installed ? Style.glassHi : "transparent")
                                opacity: modelData.installed ? 1 : 0.5
                                Text {
                                    anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                                    text: modelData.title
                                    color: Style.text; font.pixelSize: 13
                                    font.weight: modelData.current ? Font.DemiBold : Font.Normal
                                }
                                Text {
                                    anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                                    text: modelData.current ? "✓" : (modelData.installed ? "" : L.t("not installed", "не установлен"))
                                    color: modelData.current ? Style.accent : Style.faint
                                    font.pixelSize: modelData.current ? 14 : 11
                                }
                                MouseArea {
                                    id: optArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: modelData.installed && !modelData.current
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: { termMenu.close(); backend.setDefaultTerminal(modelData.id) }
                                }
                            }
                        }
                        Text {
                            visible: page.termChoices.length === 0
                            leftPadding: 10; topPadding: 6; bottomPadding: 6
                            text: L.t("No terminals found", "Терминалы не найдены")
                            color: Style.faint; font.pixelSize: 12
                        }
                    }
                }
            }
            Rectangle { // the arrow
                width: 36; height: 36; radius: 12
                color: arrowArea.containsMouse ? Style.glassHi : "transparent"
                border.color: Style.stroke
                Behavior on color { ColorAnimation { duration: Style.fast } }
                Canvas {
                    id: chevron
                    anchors.centerIn: parent
                    width: 14; height: 14
                    rotation: page.termsOpen ? 180 : 0
                    Behavior on rotation { NumberAnimation { duration: Style.med; easing.type: Easing.OutCubic } }
                    onPaint: {
                        const g = getContext("2d")
                        g.reset()
                        g.strokeStyle = Style.text
                        g.lineWidth = 2
                        g.lineCap = "round"; g.lineJoin = "round"
                        g.beginPath(); g.moveTo(2, 5); g.lineTo(7, 10); g.lineTo(12, 5); g.stroke()
                    }
                }
            }
        }
        MouseArea {
            id: arrowArea
            parent: termCard
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: 44 + termCard.padding * 2
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: (m) => {
                const p = termPick.mapFromItem(arrowArea, m.x, m.y)
                if (termPick.contains(p)) termMenu.open()
                else page.termsOpen = !page.termsOpen
            }
        }
        Text {
            text: L.t("Colours, 16 ANSI, font and opacity for every terminal. Terminals without their own integration get colours through “Any terminal”.",
                      "Цвета, 16 ANSI, шрифт и прозрачность для всех терминалов. Те, у которых нет своей интеграции, получают цвета через «Любой терминал».")
            color: Style.sub; font.pixelSize: 12
            wrapMode: Text.WordWrap; Layout.fillWidth: true
        }
        Item { // folding body
            Layout.fillWidth: true
            implicitHeight: page.termsOpen ? termList.implicitHeight : 0
            visible: implicitHeight > 0
            clip: true
            opacity: page.termsOpen ? 1 : 0
            Behavior on implicitHeight { NumberAnimation { duration: Style.med; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: Style.med } }
            ColumnLayout {
                id: termList
                width: parent.width
                spacing: 10
                Repeater {
                    model: page.terminals
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: termCol.implicitHeight + 24
                        radius: Style.radiusSm + 4
                        color: Style.glass
                        border.color: Style.stroke
                        opacity: modelData.available ? 1 : 0.55
                        ColumnLayout {
                            id: termCol
                            anchors { fill: parent; margins: 12 }
                            spacing: 8
                            IntegrationRow { item: modelData; Layout.fillWidth: true }
                            Text {
                                text: page.info[modelData.name] || ""
                                visible: text !== ""
                                color: Style.sub; font.pixelSize: 12
                                wrapMode: Text.WordWrap; Layout.fillWidth: true
                            }
                        }
                    }
                }
            }
        }
    }

    GridLayout {
        Layout.fillWidth: true
        columns: page.width > 900 ? 2 : 1
        columnSpacing: Style.gap
        rowSpacing: Style.gap
        Repeater {
            model: page.apps
            GlassCard {
                Layout.alignment: Qt.AlignTop
                opacity: modelData.available ? 1 : 0.55
                IntegrationRow { item: modelData; Layout.fillWidth: true }
                Text {
                    text: page.info[modelData.name] || ""
                    color: Style.sub; font.pixelSize: 12
                    wrapMode: Text.WordWrap; Layout.fillWidth: true
                }
            }
        }
    }
}
