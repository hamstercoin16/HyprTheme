import QtQuick
import QtQuick.Layouts

// Preview header + the mock desktop.
ColumnLayout {
    spacing: 12

    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        ColumnLayout {
            spacing: 0
            Layout.fillWidth: true
            Text { text: L.t("Live Preview", "Предпросмотр"); color: Style.text; font.pixelSize: 16; font.weight: Font.DemiBold }
            Text {
                text: backend.liveMode ? L.t("● Live: the desktop updates too", "● Live: рабочий стол тоже обновляется") : L.t("Instant preview, the system doesn't change", "Мгновенный просмотр, система не меняется")
                color: backend.liveMode ? Style.ok : Style.faint
                font.pixelSize: 11
            }
        }
        BigSwitch { compact: true; label: L.t("Menu", "Меню"); checked: preview.showMenu; onToggled: (v) => preview.showMenu = v }
    }

    // Monitor + stand + theme summary, centered vertically in the free space.
    Item {
        id: stage
        Layout.fillWidth: true
        Layout.fillHeight: true

        readonly property real ratio: 1.6
        readonly property real standH: 30
        readonly property real infoH: info.implicitHeight
        readonly property real gapV: 22
        // Show the summary only when it fits without shrinking the monitor.
        readonly property bool showInfo: height - width / ratio - standH - gapV >= infoH
        readonly property real monW: Math.min(width,
            (height - standH - (showInfo ? infoH + gapV : 0)) * ratio)

        Column {
            anchors.centerIn: parent
            spacing: 0

            Item { // monitor with a soft accent glow behind it
                width: stage.monW
                height: width / stage.ratio
                anchors.horizontalCenter: parent.horizontalCenter
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -10
                    radius: 26
                    color: "transparent"
                    border.width: 10
                    border.color: Style.alpha(Style.accent, 0.07)
                    Behavior on border.color { ColorAnimation { duration: 400 } }
                }
                Rectangle { // 16:10 screen
                    anchors.fill: parent
                    color: "black"
                    clip: true
                    LivePreview {
                        id: preview
                        anchors.fill: parent
                    }
                }
                // Bezel drawn over the screen: its inner edge is rounded, so it
                // covers the square corners of the picture (works without GPU).
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -6
                    radius: 22
                    color: "transparent"
                    border.width: 8
                    border.color: "#05060a"
                    antialiasing: true
                }
                Rectangle { // thin outer edge of the bezel
                    anchors.fill: parent
                    anchors.margins: -6
                    radius: 22
                    color: "transparent"
                    border.color: Style.strokeHi
                }
            }

            Item { // stand
                width: stage.monW
                height: stage.standH
                anchors.horizontalCenter: parent.horizontalCenter
                Rectangle { // neck
                    width: Math.max(28, stage.monW * 0.07); height: parent.height - 6
                    y: 4
                    anchors.horizontalCenter: parent.horizontalCenter
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#05060a" }
                        GradientStop { position: 1; color: Style.glassHi }
                    }
                }
                Rectangle { // base
                    width: Math.max(90, stage.monW * 0.28); height: 6
                    radius: 3
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    color: Style.glassHi
                    border.color: Style.stroke
                }
            }

            Item { width: 1; height: stage.showInfo ? stage.gapV : 0 }

            // ---- theme summary: palette strip + key parameters
            Column {
                id: info
                visible: stage.showInfo
                width: stage.monW
                spacing: 10
                anchors.horizontalCenter: parent.horizontalCenter

                readonly property var c: Style.t.colors
                readonly property var a: Style.t.appearance
                readonly property var f: Style.t.fonts
                readonly property var keys: ["background", "surface", "overlay", "text", "subtext",
                    "accent", "accent2", "border_active", "border_inactive", "urgent", "warning", "success"]

                Row { // palette strip
                    width: parent.width
                    spacing: 4
                    Repeater {
                        model: info.keys
                        Rectangle {
                            required property string modelData
                            width: (info.width - 4 * (info.keys.length - 1)) / info.keys.length
                            height: 22
                            radius: 6
                            color: info.c[modelData]
                            border.color: Style.stroke
                            Behavior on color { ColorAnimation { duration: 300 } }
                        }
                    }
                }

                Flow {
                    width: parent.width
                    spacing: 6
                    Repeater {
                        model: [
                            "Aa  " + info.f.ui + " " + info.f.ui_size,
                            "</>  " + info.f.mono + " " + info.f.mono_size,
                            L.t("◜  Rounding ", "◜  Скругление ") + info.a.rounding,
                            L.t("▢  Border ", "▢  Рамка ") + info.a.border_size,
                            L.t("⇔  Gaps ", "⇔  Отступы ") + info.a.gaps_in + " / " + info.a.gaps_out,
                            "◌  Blur " + (info.a.blur_enabled ? info.a.blur_size + "×" + info.a.blur_passes : L.t("off", "выкл")),
                            L.t("◐  Opacity ", "◐  Прозрачность ") + Math.round(info.a.active_opacity * 100) + "% / " + Math.round(info.a.inactive_opacity * 100) + "%"
                        ]
                        Rectangle {
                            required property string modelData
                            height: 26
                            width: chip.implicitWidth + 20
                            radius: 13
                            color: Style.glass
                            border.color: Style.stroke
                            Text {
                                id: chip
                                anchors.centerIn: parent
                                text: parent.modelData
                                color: Style.sub
                                font.pixelSize: 11
                            }
                        }
                    }
                }
            }
        }
    }

    // applied-vs-draft hint
    Text {
        Layout.fillWidth: true
        visible: backend.dirty
        text: L.t("Changes are only in the editor so far. “Apply” writes them to the configs (with a backup).", "Изменения пока только в редакторе. «Применить» запишет их в конфиги (с резервной копией).")
        color: Style.sub
        font.pixelSize: 11
        wrapMode: Text.WordWrap
    }
}
