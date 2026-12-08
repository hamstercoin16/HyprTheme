import QtQuick

// Plays the theme's Hyprland animations on a mini desktop, using the same
// bezier curve, speed and styles that will be written to the config.
Rectangle {
    id: st
    clip: true
    radius: 14
    color: Qt.darker(Style.t.colors.background, 1.25)
    border.color: Style.stroke

    readonly property var an: Style.t.animations
    readonly property var cl: Style.t.colors
    readonly property var curve: {
        var b = backend.beziers[an.bezier]
        return [b[0], b[1], b[2], b[3], 1, 1]
    }
    // Same base durations as the Hyprland integration (deciseconds -> ms).
    function dur(ds) { return an.enabled ? Math.max(60, ds * 100 / an.speed) : 1 }

    // ---------------------------------------------------------- window anim
    property real wp: 1          // 0 = closed, 1 = open
    property string winStyle: an.window_in
    property bool winVisible: true

    function playOpen() {
        winAnim.stop(); wsAnim.stop()
        winStyle = an.window_in
        winVisible = true
        winAnim.from = 0; winAnim.to = 1; winAnim.duration = dur(4)
        winAnim.start()
    }
    function playClose() {
        winAnim.stop(); wsAnim.stop()
        winStyle = an.window_out
        winAnim.from = 1; winAnim.to = 0; winAnim.duration = dur(3)
        winAnim.start()
    }
    function playCycle() { cycle.restart() }

    NumberAnimation {
        id: winAnim
        target: st; property: "wp"
        easing.type: Easing.BezierSpline
        easing.bezierCurve: st.curve
    }
    SequentialAnimation {
        id: cycle
        ScriptAction { script: st.playClose() }
        PauseAnimation { duration: st.dur(3) + 350 }
        ScriptAction { script: st.playOpen() }
    }

    // ---------------------------------------------------------- workspace anim
    property real sp: 0          // workspace switch progress
    property bool flipped: false
    function playWorkspace() {
        winAnim.stop()
        wp = 1
        wsAnim.stop()
        sp = 0
        wsAnim.duration = dur(4)
        wsAnim.start()
    }
    NumberAnimation {
        id: wsAnim
        target: st; property: "sp"; from: 0; to: 1
        easing.type: Easing.BezierSpline
        easing.bezierCurve: st.curve
        onFinished: { st.flipped = !st.flipped; st.sp = 0 }
    }

    function wsTransform(isOut) {
        // returns {x, y, o} for the outgoing (isOut) or incoming workspace
        var s = an.workspace, p = sp, W = width, H = height
        var dir = isOut ? -1 : 1
        var base = isOut ? p : p - 1           // out: 0 -> 1, in: -1 -> 0
        if (s === "slide") return { x: -base * W, y: 0, o: 1 }
        if (s === "slidevert") return { x: 0, y: -base * H, o: 1 }
        if (s === "fade") return { x: 0, y: 0, o: isOut ? 1 - p : p }
        if (s === "slidefade") return { x: -base * W * 0.2, y: 0, o: isOut ? 1 - p : p }
        return { x: 0, y: -base * H * 0.2, o: isOut ? 1 - p : p }
    }

    component MiniWin: Rectangle {
        property bool focused: false
        radius: Style.t.appearance.rounding * 0.6
        color: st.cl.surface
        border.width: Math.max(1, Style.t.appearance.border_size)
        border.color: focused ? st.cl.border_active : st.cl.border_inactive
        Rectangle { // title strip
            width: parent.width - 16; height: 6; radius: 3; x: 8; y: 8
            color: Style.alpha(Qt.color(st.cl.text), 0.25)
        }
        Rectangle { width: parent.width * 0.5; height: 6; radius: 3; x: 8; y: 20; color: Style.alpha(Qt.color(st.cl.accent), 0.7) }
    }

    component Workspace: Item {
        id: ws
        property int number: 1
        property bool demo: false
        width: st.width; height: st.height
        readonly property real g: 10
        MiniWin {
            x: ws.g; y: ws.g + 18
            width: ws.demo ? (ws.width - ws.g * 3) * 0.5 : ws.width - ws.g * 2
            height: ws.height - ws.g * 2 - 18
            focused: !ws.demo
        }
        // the window that opens / closes
        MiniWin {
            id: demoWin
            visible: ws.demo
            focused: true
            x: ws.width * 0.5 + ws.g * 0.5; y: ws.g + 18
            width: (ws.width - ws.g * 3) * 0.5
            height: ws.height - ws.g * 2 - 18
            readonly property string s: st.winStyle
            readonly property real p: st.wp
            opacity: (st.an.fade || s === "fade") ? Math.max(0, Math.min(1, p)) : (p > 0.001 ? 1 : 0)
            transform: [
                Scale {
                    origin.x: demoWin.width / 2
                    origin.y: demoWin.height / 2
                    xScale: demoWin.s === "popin" ? 0.8 + 0.2 * demoWin.p
                          : demoWin.s === "gnomed" ? Math.max(0, demoWin.p) : 1
                    yScale: demoWin.s === "popin" ? 0.8 + 0.2 * demoWin.p
                          : demoWin.s === "gnomed" ? Math.max(0.02, demoWin.p) : 1
                },
                Translate {
                    x: demoWin.s === "slide" ? (1 - demoWin.p) * (ws.width - demoWin.x) : 0
                }
            ]
        }
        Text {
            x: ws.g; y: 4
            text: L.t("workspace ", "рабочий стол ") + ws.number
            color: st.cl.subtext
            font.pixelSize: 10
        }
    }

    Workspace {
        number: st.flipped ? 2 : 1
        demo: !st.flipped
        readonly property var tr: st.wsTransform(true)
        x: tr.x; y: tr.y; opacity: tr.o
        z: 1
    }
    Workspace {
        number: st.flipped ? 1 : 2
        demo: st.flipped
        readonly property var tr: st.wsTransform(false)
        visible: st.sp > 0
        x: tr.x; y: tr.y; opacity: tr.o
        z: 2
    }

    Rectangle { // "animations off" badge
        visible: !st.an.enabled
        anchors.centerIn: parent
        width: off.implicitWidth + 24; height: 30; radius: 15
        color: Qt.rgba(0, 0, 0, 0.6)
        z: 10
        Text { id: off; anchors.centerIn: parent; text: L.t("Animations off: everything is instant", "Анимации выключены: всё мгновенно"); color: "white"; font.pixelSize: 12 }
    }
}
