import QtQuick
import QtQuick.Layouts

Page {
    id: page
    title: "Animations"
    subtitle: "Каждая настройка сразу проигрывается на сцене ниже — с той же кривой и скоростью, что уйдут в Hyprland."
    readonly property var an: Style.t.animations

    // play after the backend has updated the theme
    function after(fn) { Qt.callLater(fn) }

    GlassCard {
        title: "Сцена"
        headerRight: [
            AppButton { text: "Открыть окно"; icon: "▣"; onClicked: stage.playOpen() },
            AppButton { text: "Закрыть окно"; icon: "▢"; onClicked: stage.playClose() },
            AppButton { text: "Рабочий стол"; icon: "⇆"; onClicked: stage.playWorkspace() }
        ]
        AnimationStage {
            id: stage
            Layout.fillWidth: true
            Layout.preferredHeight: 260
        }
        BigSwitch {
            label: "Анимации включены"
            description: "Выключи, чтобы всё происходило мгновенно"
            checked: page.an.enabled
            onToggled: (v) => { backend.setValue("animations.enabled", v); page.after(stage.playCycle) }
        }
        LabeledSlider {
            label: "Скорость"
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
        title: "Кривая движения"
        subtitle: "Bezier-кривая, по которой ускоряются и замедляются все анимации"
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
        title: "Окна"
        readonly property var styleLabels: ({ popin: "Pop-in", slide: "Выезд", gnomed: "GNOME", fade: "Растворение" })
        ChoiceChips {
            label: "Открытие окна"
            model: backend.windowStyles
            labels: winCard.styleLabels
            current: page.an.window_in
            onPicked: (v) => { backend.setValue("animations.window_in", v); page.after(stage.playOpen) }
        }
        ChoiceChips {
            label: "Закрытие окна"
            model: backend.windowStyles
            labels: winCard.styleLabels
            current: page.an.window_out
            onPicked: (v) => { backend.setValue("animations.window_out", v); page.after(stage.playCycle) }
        }
        BigSwitch {
            label: "Плавное появление (fade)"
            checked: page.an.fade
            onToggled: (v) => { backend.setValue("animations.fade", v); page.after(stage.playCycle) }
        }
    }

    GlassCard {
        title: "Рабочие столы"
        ChoiceChips {
            label: "Переключение рабочих столов"
            model: backend.workspaceStyles
            labels: ({ slide: "Горизонтально", slidevert: "Вертикально", fade: "Растворение",
                       slidefade: "Сдвиг + fade", slidefadevert: "Верт. сдвиг + fade" })
            current: page.an.workspace
            onPicked: (v) => { backend.setValue("animations.workspace", v); page.after(stage.playWorkspace) }
        }
    }
}
