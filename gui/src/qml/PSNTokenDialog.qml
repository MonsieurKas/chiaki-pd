import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material

import org.chiaki.pd

import "controls" as C

DialogView {
    id: dialog
    property string psnurl: ""
    property bool expired: false
    property bool returnToCaller: false
    property bool closing: false
    property bool urlCopiedFeedback: false
    title: {
        if(expired)
            qsTr("Credentials Expired: Refresh PSN Remote Connection")
        else
            qsTr("Sign in with PlayStation Network")
    }
    buttonText: qsTr("Complete Sign-In")
    buttonEnabled: url.text.trim().length > 0
    buttonVisible: false
    onAccepted: {
        logArea.text = "";
        logDialog.standardButtons = Dialog.Cancel;
        logDialog.open();
        Chiaki.initPsnAuth(url.text.trim(), function(msg, ok, done) {
            if(ok)
                Chiaki.settings.remotePlayAsk = false;
            if (!done)
                logArea.text += msg + "\n";
            else
            {
                logArea.text += msg + "\n";
                logDialog.standardButtons = Dialog.Close;
            }
        });
    }
    StackView.onActivated: {
        if (!returnToCaller)
            Chiaki.settings.remotePlayAsk = true;
        nativeTokenForm.visible = true;
        nativeTokenForm.forceActiveFocus(Qt.TabFocusReason);
        if(Qt.platform.os == "linux" || Qt.platform.os == "osx")
            extBrowserButton.clicked();
    }
    function close() {
        if(webView.web)
        {
            dialog.closing = true;
            if(Chiaki.settings.remotePlayAsk)
                reloadTimer.start();
            else
                cacheClearTimer.start();
        }
        else
            root.closeDialog();
    }

    Item {
        Item {
            id: nativeTokenForm
            visible: false
            Keys.onPressed: (event) => {
                if (event.modifiers)
                    return;
                switch (event.key) {
                case Qt.Key_PageUp:
                    reloadButton.clicked();
                    event.accepted = true;
                    break;
                case Qt.Key_PageDown:
                    extBrowserButton.clicked();
                    event.accepted = true;
                    break;
                }
            }
            anchors.fill: parent
            ToolBar {
                id: psnTokenToolbar
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                }
                height: 80

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: 10
                        rightMargin: 10
                    }
                    Button {
                        id: reloadButton
                        Layout.fillHeight: true
                        Layout.preferredWidth: 350
                        flat: true
                        text: "reload + clear cookies"
                        Image {
                            anchors {
                                left: parent.left
                                verticalCenter: parent.verticalCenter
                                leftMargin: 12
                            }
                            width: 28
                            height: 28
                            sourceSize: Qt.size(width, height)
                            source: "qrc:/icons/l1.svg"
                        }
                        onClicked: reloadTimer.start()
                        Material.roundedScale: Material.SmallScale
                        focusPolicy: Qt.NoFocus
                    }
                    ProgressBar {
                        id: browserProgresss
                        Layout.fillHeight: true
                        Layout.preferredWidth: 300
                        from: 0
                        to: 100
                        value: webView.web ? webView.web.loadProgress : 0
                        Material.roundedScale: Material.SmallScale
                        focusPolicy: Qt.NoFocus
                    }
                    Button {
                        id: extBrowserButton
                        Layout.fillHeight: true
                        Layout.preferredWidth: 300
                        flat: true
                        Image {
                            anchors {
                                left: parent.left
                                verticalCenter: parent.verticalCenter
                                leftMargin: 12
                            }
                            width: 28
                            height: 28
                            sourceSize: Qt.size(width, height)
                            source: "qrc:/icons/r1.svg"
                        }
                        focusPolicy: Qt.NoFocus
                        text: "Use external browser"
                        onClicked: {
                            nativeTokenForm.visible = false;
                            psnTokenToolbar.visible = false;
                            nativeErrorGrid.visible = false;
                            webView.visible = false;
                            linkgrid.visible = true;
                            dialog.buttonVisible = true;
                            psnurl = Chiaki.openPsnLink();
                            if(psnurl)
                            {
                                openurl.selectAll();
                                openurl.copy();
                            }
                            pasteUrl.forceActiveFocus(Qt.TabFocusReason);
                        }
                    }
                }
            }
            Timer {
                id: reloadTimer
                interval: 0
                running: false
                onTriggered: {
                    Chiaki.clearCookies(webView.web.profile);
                    webView.web.profile.clearHttpCache();
                }
            }

            Timer {
                id: cacheClearTimer
                interval: 0
                running: false
                onTriggered: {
                    webView.web.profile.clearHttpCache();
                }
            }

            GridLayout {
                id: nativeErrorGrid
                visible: false
                anchors {
                    top: psnTokenToolbar.bottom
                    left: parent.left
                    right: parent.right
                    topMargin: 50
                }
                columns: 2
                rowSpacing: 10
                columnSpacing: 20
                Label {
                    id: nativeErrorHeader
                    text: "Retrieving PSN account ID failed with error: "
                    Layout.fillHeight: true
                    Layout.preferredWidth: 400
                    Layout.leftMargin: 20
                }

                Label {
                    id: nativeErrorLabel
                    Layout.fillHeight: true
                    Layout.preferredWidth: 400
                    Layout.leftMargin: 20
                }

                Label {
                    id: retryButton
                    text: "Retry process"
                    Layout.fillHeight: true
                    Layout.preferredWidth: 300
                    Layout.leftMargin: 20
                }
                C.Button {
                    firstInFocusChain: true
                    lastInFocusChain: true
                    text: "Retry"
                    onClicked: {
                        nativeErrorGrid.visible = false;
                        nativeErrorLabel.text = "";
                        nativeErrorLabel.visible = false;
                        webView.visible = true;
                        webView.web.url = Chiaki.psnLoginUrl();
                    }
                    Layout.preferredWidth: 200
                    Layout.fillHeight: true
                    Layout.leftMargin: 20
                }
            }
            Item {
                id: webView
                property Item web: null
                anchors {
                    top: psnTokenToolbar.bottom
                    bottom: parent.bottom
                    left: parent.left
                    right: parent.right
                    leftMargin: 10
                    rightMargin: 10
                }
                property bool started: false
                Component.onCompleted: {
                    try {
                        web = Qt.createQmlObject("
                        import QtWebEngine
                        import QtQuick.Controls
                        import org.chiaki.pd
                        WebEngineView {
                            profile {
                                offTheRecord: false
                                storageName: 'psn-token'
                                onClearHttpCacheCompleted: {
                                    if(dialog.closing)
                                        root.closeDialog();
                                    else
                                        webView.web.reload();
                                }
                            }
                            settings {
                                // Load larger touch icons
                                touchIconsEnabled: true
                                localContentCanAccessRemoteUrls: true
                            }

                            onContextMenuRequested: (request) => request.accepted = true;
                            onNavigationRequested: (request) => {
                                if (Chiaki.checkPsnRedirectURL(request.url)) {
                                    logArea.text = '';
                                    logDialog.standardButtons = Dialog.Cancel;
                                    logDialog.open();
                                    Chiaki.initPsnAuth(request.url, function(msg, ok, done) {
                                        if (ok)
                                            Chiaki.settings.remotePlayAsk = false;
                                        if (!done)
                                            logArea.text += msg + '\n';
                                        else
                                        {
                                            logArea.text += msg + '\n';
                                            logDialog.standardButtons = Dialog.Close;
                                        }
                                    });
                                    request.reject();
                                }
                                else
                                    request.accept();
                            }
                            onCertificateError: console.error(error.description);
                        }", webView, "webView");
                        Chiaki.setWebEngineHints(web.profile);
                        web.url = Chiaki.psnLoginUrl();
                        web.anchors.fill = webView;
                    } catch (error) {
                        console.error('Create webengine view failed with error:' + error);
                        extBrowserButton.clicked();
                    }
                }
            }
        }
        ColumnLayout {
            id: linkgrid
            visible: false
            anchors {
                top: parent.top
                horizontalCenter: parent.horizontalCenter
                topMargin: 36
            }
            width: Math.min(parent.width - 64, 680)
            spacing: 16

            C.SettingsCard {
                title: qsTr("Browser Sign-In Steps")
                subtitle: qsTr("Complete PSN authentication in your web browser, then paste the final redirect URL below")
                accentBorder: true

                // Step 1
                C.SettingsRow {
                    showDivider: false
                    title: qsTr("1. Sign in via your web browser")
                    description: qsTr("A Sony PlayStation login page was opened. Re-open or copy the URL if needed.")

                    RowLayout {
                        spacing: 8

                        C.Button {
                            text: qsTr("Open Browser Again")
                            onClicked: {
                                psnurl = Chiaki.openPsnLink();
                                if (psnurl) {
                                    openurl.selectAll();
                                    openurl.copy();
                                }
                            }
                        }

                        C.Button {
                            id: copyUrl
                            text: dialog.urlCopiedFeedback ? qsTr("Copied!") : qsTr("Copy Login URL")
                            visible: Boolean(psnurl)
                            onClicked: {
                                openurl.selectAll();
                                openurl.copy();
                                dialog.urlCopiedFeedback = true;
                                copyResetTimer.restart();
                            }
                        }
                    }
                }

                // Hidden field used for clipboard copy
                TextField {
                    id: openurl
                    echoMode: Chiaki.settings.streamerMode ? TextInput.Password : TextInput.Normal
                    text: psnurl
                    visible: false
                }

                Timer {
                    id: copyResetTimer
                    interval: 1800
                    onTriggered: dialog.urlCopiedFeedback = false
                }

                // Step 2
                C.SettingsRow {
                    title: qsTr("2. Copy the final redirect URL")
                    description: qsTr("After signing in, your browser lands on a blank 'redirect' page. Copy the entire URL from the browser's address bar.")
                }

                // Step 3
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: "#12FFFFFF"
                    }

                    Label {
                        text: qsTr("3. Paste the redirect URL below")
                        font.pixelSize: 15
                        font.weight: Font.Medium
                        color: "#F1F5F9"
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        C.TextField {
                            id: url
                            Layout.fillWidth: true
                            placeholderText: "https://remoteplay.dl.playstation.net/remoteplay/redirect?code=..."
                            echoMode: Chiaki.settings.streamerMode ? TextInput.Password : TextInput.Normal
                            firstInFocusChain: true
                            onAccepted: if (dialog.buttonEnabled) dialog.accepted()
                        }

                        C.Button {
                            id: pasteUrl
                            text: qsTr("Paste URL")
                            lastInFocusChain: true
                            onClicked: {
                                url.readOnly = false;
                                url.forceActiveFocus(Qt.TabFocusReason);
                                url.paste();
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 6

                        Item { Layout.fillWidth: true }

                        C.Button {
                            primary: true
                            implicitWidth: 210
                            implicitHeight: 42
                            text: qsTr("Complete PSN Sign-In")
                            enabled: dialog.buttonEnabled
                            onClicked: dialog.accepted()
                        }
                    }
                }
            }
        }

        Item {
            Dialog {
                id: logDialog
                parent: Overlay.overlay
                x: Math.round((root.width - width) / 2)
                y: Math.round((root.height - height) / 2)
                title: qsTr("Create PSN Automatic Remote Connection Token")
                modal: true
                closePolicy: Popup.NoAutoClose
                standardButtons: Dialog.Cancel
                Material.roundedScale: Material.MediumScale
                onOpened: logArea.forceActiveFocus(Qt.TabFocusReason)
                onClosed: {
                    if (dialog.returnToCaller)
                        dialog.close();
                    else
                        root.showMainView();
                }

                Flickable {
                    id: logFlick
                    implicitWidth: 600
                    implicitHeight: 400
                    clip: true
                    contentWidth: logArea.contentWidth
                    contentHeight: logArea.contentHeight
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    ScrollBar.vertical: ScrollBar {
                        id: logScrollbar
                        policy: ScrollBar.AlwaysOn
                        visible: logFlick.contentHeight > logFlick.implicitHeight
                    }

                    Label {
                        id: logArea
                        width: logFlick.width
                        wrapMode: TextEdit.Wrap
                        Keys.onReturnPressed: if (logDialog.standardButtons == Dialog.Close) logDialog.close()
                        Keys.onEscapePressed: logDialog.close()
                        Keys.onPressed: (event) => {
                            switch (event.key) {
                            case Qt.Key_Up:
                                if(logScrollbar.position > 0.001)
                                    logFlick.flick(0, 500);
                                event.accepted = true;
                                break;
                            case Qt.Key_Down:
                                if(logScrollbar.position < 1.0 - logScrollbar.size - 0.001)
                                    logFlick.flick(0, -500);
                                event.accepted = true;
                                break;
                            }
                        }
                    }
                }
            }
        }
    }
}