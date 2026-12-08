import QtQuick
import QtQuick.Layouts

Page {
    id: page
    title: L.t("Animations", "Анимации")
    subtitle: L.t("Every setting plays right away on the stage below, with the same curve and speed that go to Hyprland.", "Каждая настройка сразу проигрывается на сцене ниже — с той же кривой и скоростью, что уйдут в Hyprland.")
    readonly property var an: Style.t.animations

    // play after the backend has updated the theme
    function after(fn) { Qt.callLater(fn) }

    GlassCard {
        title: L.t("Stage", "Сцена")
        headerRight: [
            AppButton { text: L.t("Open window", "Открыть окно"); icon: "▣"; onClicked: stage.playOpen() },
            AppButton { text: L.t("Close window", "Закрыть окно"); icon: "▢"; onClicked: stage.playClose() },
            AppButton { text: L.t("Workspace", "Рабочий стол"); icon: "⇆"; onClicked: stage.playWorkspace() }
        ]
        AnimationStage {
            id: stage
            Layout.fillWidth: true
            Layout.preferredHeight: 260
        }
        BigSwitch {
            label: L.t("Animations on", "Анимации включены")
            description: L.t("Turn off to make everything instant", "Выключи, чтобы всё происходило мгновенно")
            checked: page.an.enabled
            onToggled: (v) => { backend.setValue("animations.enabled", v); page.after(stage.playCycle) }
        }
        LabeledSlider {
            label: L.t("Speed", "Скорость")
            from: 0.25; to: 4; stepSize: 0.05; decimals: 2; suffix: "×"
            value: page.an.speed
            enabledState: page.an.enabled
            onMoved: (v) => backend.setValue("animations.speed", v)
        }
        // replay once dragging pauses
        Timer {
            id: replay
            interval: 350
            onTriggered: stage.playCycle()
        }
        Connections {
            target: backend
            property real lastSpeed: page.an.speed
            function onThemeChanged() {
                if (page.an.speed !== lastSpeed) { lastSpeed = page.an.speed; replay.restart() }
            }
        }
    }

    GlassCard {
        title: L.t("Motion curve", "Кривая движения")
        subtitle: L.t("The Bézier curve every animation speeds up and slows down along", "Bezier-кривая, по которой ускоряются и замедляются все анимации")
        Flow {
            Layout.fillWidth: true
            spacing: 12
            Repeater {
                model: Object.keys(backend.beziers)
                Rectangle {
                    readonly property bool on: modelData === page.an.bezier
                    width: 150; height: 128
                    radius: 14
                    color: on ? Style.alpha(Style.accent, 0.16) : bm.containsMouse ? Style.glassHi : Style.glass
                    border.color: on ? Style.accent : Style.stroke
                    BezierCanvas {
                        x: 10; y: 8
                        width: parent.width - 20; height: 86
                        points: backend.beziers[modelData]
                        selected: parent.on || bm.containsMouse
                        lineColor: parent.on ? Style.accent : Style.sub
                    }
                    Text {
                        anchors.bottom: parent.bottom; anchors.bottomMargin: 10
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: modelData
                        color: parent.on ? Style.text : Style.sub
                        font.pixelSize: 13
                        font.weight: parent.on ? Font.DemiBold : Font.Normal
                    }
                    MouseArea {
                        id: bm
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { backend.setValue("animations.bezier", modelData); page.after(stage.playCycle) }
                    }
                }
            }
        }
    }

    GlassCard {
        id: winCard
        title: L.t("Windows", "Окна")
        readonly property var styleLabels: ({ popin: "Pop-in", slide: L.t("Slide", "Выезд"), gnomed: "GNOME", fade: L.t("Fade", "Растворение") })
        ChoiceChips {
            label: L.t("Window open", "Открытие окна")
            model: backend.windowStyles
            labels: winCard.styleLabels
            current: page.an.window_in
            onPicked: (v) => { backend.setValue("animations.window_in", v); page.after(stage.playOpen) }
        }
        ChoiceChips {
            label: L.t("Window close", "Закрытие окна")
            model: backend.windowStyles
            labels: winCard.styleLabels
            current: page.an.window_out
            onPicked: (v) => { backend.setValue("animations.window_out", v); page.after(stage.playCycle) }
        }
        BigSwitch {
            label: L.t("Fade in", "Плавное появление (fade)")
            checked: page.an.fade
            onToggled: (v) => { backend.setValue("animations.fade", v); page.after(stage.playCycle) }
        }
    }

    GlassCard {
        title: L.t("Workspaces", "Рабочие столы")
        ChoiceChips {
            label: L.t("Workspace switching", "Переключение рабочих столов")
            model: backend.workspaceStyles
            labels: ({ slide: L.t("Horizontal", "Горизонтально"), slidevert: L.t("Vertical", "Вертикально"), fade: L.t("Fade", "Растворение"),
                       slidefade: L.t("Slide + fade", "Сдвиг + fade"), slidefadevert: L.t("Vertical slide + fade", "Верт. сдвиг + fade") })
            current: page.an.workspace
            onPicked: (v) => { backend.setValue("animations.workspace", v); page.after(stage.playWorkspace) }
        }
    }
}
