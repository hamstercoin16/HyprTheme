import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Effects
import QtQuick.Layouts
import QtWebEngine

// The real pinterest.com in an embedded Chromium. Cookies and cache are
// kept on disk (profile "pinterest"), so the login survives restarts.
ColumnLayout {
    id: br
    spacing: 10

    readonly property url home: "https://www.pinterest.com/"
    readonly property bool onPin: /\/pin\/[^/]+/.test(view.url.toString())
    readonly property bool fx: GraphicsInfo.api !== GraphicsInfo.Software

    function isPinImage(u) { return /^https:\/\/([a-z0-9-]+\.)*pinimg\.com\//.test(u) }

    // Largest pinimg picture on screen: the pin itself on a pin page.
    readonly property string largestImageJs: "(function(){var best='',area=0;" +
        "document.querySelectorAll('img').forEach(function(i){var s=i.currentSrc||i.src;" +
        "if(!/pinimg\\.com/.test(s))return;var r=i.getBoundingClientRect();" +
        "if(r.bottom<0||r.top>innerHeight)return;var a=r.width*r.height;" +
        "if(a>area){area=a;best=s}});" +
        // GIF pins play as <video>; its poster names the pin's picture.
        "document.querySelectorAll('video[poster]').forEach(function(v){var s=v.poster;" +
        "if(!/pinimg\\.com/.test(s))return;var r=v.getBoundingClientRect();" +
        "if(r.bottom<0||r.top>innerHeight)return;var a=r.width*r.height;" +
        "if(a>=area){area=a;best=s}});" +
        "if(!best){var m=document.querySelector('meta[property=\"og:image\"]');if(m)best=m.content}" +
        "return best})()"

    // Picture under a point: pins are covered by overlays, so a right click
    // rarely lands on the <img> itself.
    function imageAtJs(x, y) {
        return "(function(){var l=document.elementsFromPoint(" + x + "," + y + ");" +
            "for(var k=0;k<l.length;k++){var e=l[k];" +
            "var i=e.tagName==='IMG'?e:(e.querySelector&&e.querySelector('img'));" +
            "if(i){var s=i.currentSrc||i.src;if(/pinimg\\.com/.test(s))return s}}" +
            "return ''})()"
    }

    function go(u) { view.url = u }

    function grabPin(apply) {
        view.runJavaScript(largestImageJs, function(src) {
            if (src && isPinImage(src)) backend.savePinterestImage(src, apply)
            else backend.toast(L.t("Couldn't find the pin's picture on the page", "Не нашёл картинку пина на странице"), "error")
        })
    }

    WebEngineProfile {
        id: pinProfile
        storageName: "pinterest"
        offTheRecord: false
        persistentCookiesPolicy: WebEngineProfile.ForcePersistentCookies
        httpCacheType: WebEngineProfile.DiskHttpCache
        // Look like plain Chrome: some sites treat "QtWebEngine" as unsupported.
        Component.onCompleted: httpUserAgent = httpUserAgent.replace(/\s*QtWebEngine\/[\d.]+/, "")

        onDownloadRequested: function(download) {
            if (br.isPinImage(download.url.toString())) {
                // Pinterest's own "Download image": take the original size instead.
                download.cancel()
                backend.savePinterestImage(download.url.toString(), false)
                return
            }
            download.downloadDirectory = backend.pinterestDir
            download.accept()
            download.isFinishedChanged.connect(function() {
                if (download.state === WebEngineDownloadRequest.DownloadCompleted)
                    backend.pinterestDownloaded(download.downloadDirectory + "/" + download.downloadFileName)
            })
        }
    }

    // ------------------------------------------------------------ toolbar
    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        AppButton { icon: "‹"; tip: L.t("Back", "Назад"); enabledState: view.canGoBack; onClicked: view.goBack() }
        AppButton { icon: "›"; tip: L.t("Forward", "Вперёд"); enabledState: view.canGoForward; onClicked: view.goForward() }
        AppButton {
            icon: view.loading ? "✕" : "⟳"
            tip: view.loading ? L.t("Stop", "Остановить") : L.t("Reload", "Обновить")
            onClicked: view.loading ? view.stop() : view.reload()
        }
        AppButton { icon: "⌂"; tip: L.t("Pinterest home", "Главная Pinterest"); onClicked: view.url = br.home }

        Rectangle { // address
            Layout.fillWidth: true
            implicitHeight: 38
            radius: 19
            color: Style.glass
            border.color: Style.stroke
            clip: true
            Text {
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideMiddle
                text: view.url.toString().replace(/^https?:\/\/(www\.)?/, "")
                color: Style.sub
                font.pixelSize: 12
            }
            Rectangle { // load progress
                anchors.bottom: parent.bottom
                height: 2
                width: parent.width * view.loadProgress / 100
                visible: view.loading
                color: Style.accent
            }
        }

        AppButton {
            visible: br.onPin
            icon: "⤓"
            text: L.t("To library", "В библиотеку")
            tip: L.t("Download the pin's picture at original size", "Скачать картинку пина в оригинальном размере")
            busy: backend.pinBusy
            onClicked: br.grabPin(false)
        }
        AppButton {
            visible: br.onPin
            kind: "primary"
            icon: "▦"
            text: L.t("Set as wallpaper", "На обои")
            tip: L.t("Download and put it on the desktop right away", "Скачать и сразу поставить на рабочий стол")
            busy: backend.pinBusy
            onClicked: br.grabPin(true)
        }
    }

    // ------------------------------------------------------------ browser
    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        Rectangle {
            anchors.fill: parent
            radius: Style.radius
            color: "white"
            border.color: Style.stroke
        }

        WebEngineView {
            id: view
            anchors.fill: parent
            profile: pinProfile
            url: br.home
            settings.fullScreenSupportEnabled: false
            // Rounded corners like the rest of the app (GPU only).
            layer.enabled: br.fx
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: viewMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }

            // Links that open a new tab stay in this view.
            onNewWindowRequested: function(request) { view.url = request.requestedUrl }

            onContextMenuRequested: function(request) {
                if (request.isContentEditable)
                    return  // text fields keep the normal copy/paste menu
                request.accepted = true
                menu.linkUrl = request.linkUrl.toString()
                menu.selectedText = request.selectedText
                var direct = request.mediaType === ContextMenuRequest.MediaTypeImage
                             && br.isPinImage(request.mediaUrl.toString())
                if (direct) {
                    menu.imageUrl = request.mediaUrl.toString()
                    menu.popup()
                    return
                }
                var z = view.zoomFactor
                view.runJavaScript(br.imageAtJs(request.position.x / z, request.position.y / z), function(src) {
                    menu.imageUrl = src && br.isPinImage(src) ? src : ""
                    menu.popup()
                })
            }
        }

        Item {
            id: viewMask
            anchors.fill: parent
            visible: false
            layer.enabled: true
            Rectangle { anchors.fill: parent; radius: Style.radius; color: "black" }
        }
    }

    // ------------------------------------------------------------ context menu
    Menu {
        id: menu
        property string imageUrl: ""
        property string linkUrl: ""
        property string selectedText: ""

        background: Rectangle {
            implicitWidth: 240
            radius: 12
            color: "#161821"
            border.color: Style.strokeHi
        }
        delegate: MenuItem {
            id: mi
            implicitHeight: visible ? 36 : 0
            contentItem: Text {
                leftPadding: 6
                text: mi.text
                color: mi.enabled ? Style.text : Style.faint
                font.pixelSize: 13
                verticalAlignment: Text.AlignVCenter
            }
            background: Rectangle {
                radius: 8
                anchors.fill: parent
                anchors.margins: 3
                color: mi.highlighted ? Style.alpha(Style.accent, 0.22) : "transparent"
            }
        }

        MenuItem {
            text: L.t("▦  Set as wallpaper", "▦  Поставить на обои")
            enabled: menu.imageUrl !== ""
            onTriggered: backend.savePinterestImage(menu.imageUrl, true)
        }
        MenuItem {
            text: L.t("⤓  To wallpaper library", "⤓  В библиотеку обоев")
            enabled: menu.imageUrl !== ""
            onTriggered: backend.savePinterestImage(menu.imageUrl, false)
        }
        MenuSeparator {
            contentItem: Rectangle { implicitHeight: 1; color: Style.stroke }
        }
        MenuItem {
            text: L.t("⧉  Copy", "⧉  Копировать")
            enabled: menu.selectedText !== ""
            onTriggered: view.triggerWebAction(WebEngineView.Copy)
        }
        MenuItem {
            text: L.t("🔗  Copy link", "🔗  Копировать ссылку")
            enabled: menu.linkUrl !== ""
            onTriggered: backend.copyText(menu.linkUrl)
        }
        MenuItem { text: L.t("‹  Back", "‹  Назад"); enabled: view.canGoBack; onTriggered: view.goBack() }
        MenuItem { text: L.t("⟳  Reload", "⟳  Обновить"); onTriggered: view.reload() }
    }
}
