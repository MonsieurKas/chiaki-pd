import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material

import org.chiaki.pd

import "controls" as C

DialogView {
    id: dialog
    property var callback: null
    property bool login
    property bool submitting: false
    property bool closing: false
    property string psnurl: ""
    property bool urlCopiedFeedback: false
    title: login ? qsTr("PSN Login") : qsTr("PSN Public Lookup")
    buttonVisible: false
    buttonText: qsTr("Get Account ID")
    buttonEnabled: !submitting && url.text.trim()
    onAccepted: {
        submitting = true;
        Chiaki.handlePsnLoginRedirect(url.text.trim());
    }
    StackView.onActivated: {
        if(login)
        {
            nativeLoginForm.visible = true;
            nativeLoginForm.forceActiveFocus(Qt.TabFocusReason);
            if(Qt.platform.os == "linux" || Qt.platform.os == "osx")
                extBrowserButton.clicked();
        }
        else
        {
            accountForm.visible = true
            usernameField.forceActiveFocus(Qt.TabFocusReason)
            usernameField.readOnly = false;
            Qt.inputMethod.show();
        }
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
            id: nativeLoginForm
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
            visible: false
            ToolBar {
                id: psnLoginToolbar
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
                            nativeLoginForm.visible = false;
                            psnLoginToolbar.visible = false;
                            nativeErrorGrid.visible = false;
                            webView.visible = false;
                            loginForm.visible = true;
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
                    top: psnLoginToolbar.bottom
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
                    top: psnLoginToolbar.bottom
                    bottom: parent.bottom
                    left: parent.left
                    right: parent.right
                    leftMargin: 10
                    rightMargin: 10
                }
                Component.onCompleted: {
                    try {
                        web = Qt.createQmlObject("
                        import QtWebEngine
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
                            }

                            onContextMenuRequested: (request) => request.accepted = true;
                            onNavigationRequested: (request) => {
                                if (Chiaki.checkPsnRedirectURL(request.url)) {
                                    Chiaki.handlePsnLoginRedirect(request.url)
                                    request.reject();
                                }
                                else
                                    request.accept();
                            }
                            onCertificateError: console.error(error.description);
                        }", webView, "webView");
                        Chiaki.setWebEngineHints(web.profile);
                        webView.web.url = Chiaki.psnLoginUrl();
                        web.anchors.fill = webView;
                    } catch (error) {
                        console.error('Create webengine view failed with error:' + error);
                        extBrowserButton.clicked();
                    }
                }
            }
        }
        ColumnLayout {
            id: loginForm
            anchors {
                top: parent.top
                horizontalCenter: parent.horizontalCenter
                topMargin: 36
            }
            width: Math.min(parent.width - 64, 680)
            visible: false
            spacing: 16

            C.SettingsCard {
                title: qsTr("Browser Sign-In Steps")
                subtitle: qsTr("Sign in with your PSN account in your browser, then paste the redirect URL below")
                accentBorder: true

                Label {
                    id: errorHeader
                    Layout.fillWidth: true
                    visible: false
                    font.pixelSize: 13
                    font.bold: true
                    color: "#FDA4AF"
                    text: qsTr("Retrieving PSN account ID failed:")
                }

                Label {
                    id: errorLabel
                    Layout.fillWidth: true
                    visible: false
                    font.pixelSize: 12
                    color: "#FDA4AF"
                    wrapMode: Text.WordWrap
                }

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

                C.SettingsRow {
                    title: qsTr("2. Copy the final redirect URL")
                    description: qsTr("After signing in, your browser lands on a blank 'redirect' page. Copy the full URL from your browser's address bar.")
                }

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
                            implicitWidth: 190
                            implicitHeight: 42
                            text: qsTr("Get Account ID")
                            enabled: dialog.buttonEnabled
                            onClicked: dialog.accepted()
                        }
                    }
                }
            }
        }

        ColumnLayout {
            id: accountForm
            anchors {
                top: parent.top
                horizontalCenter: parent.horizontalCenter
                topMargin: 48
            }
            width: Math.min(parent.width - 64, 560)
            visible: false
            spacing: 16

            C.SettingsCard {
                title: qsTr("Find PSN Account ID by Username")
                subtitle: qsTr("Requires your PSN privacy settings to allow anyone to find you in search")
                accentBorder: true

                Label {
                    id: formLabel
                    Layout.fillWidth: true
                    visible: text.length > 0
                    font.pixelSize: 13
                    color: "#FDA4AF"
                    wrapMode: Text.WordWrap
                    text: ""
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    C.TextField {
                        id: usernameField
                        echoMode: Chiaki.settings.streamerMode ? TextInput.Password : TextInput.Normal
                        Layout.fillWidth: true
                        firstInFocusChain: true
                        placeholderText: qsTr("PSN Online Username")
                        onAccepted: submitButton.clicked()
                    }

                    C.Button {
                        id: submitButton
                        primary: true
                        implicitWidth: 130
                        lastInFocusChain: true
                        text: qsTr("Find ID")
                        onClicked: {
                            const username = usernameField.text.trim();
                            if (!username.length || !enabled)
                                return;
                            formLabel.text = "";
                            const request = new XMLHttpRequest();
                            request.onreadystatechange = function() {
                                if (request.readyState === XMLHttpRequest.DONE) {
                                    if (request.status >= 200 && request.status < 300) {
                                        try {
                                            const response = JSON.parse(request.responseText);
                                            const accountId = response["encoded_id"];
                                            if (accountId) {
                                                dialog.callback(accountId);
                                                dialog.close();
                                            } else {
                                                enabled = true;
                                                formLabel.text = qsTr("Error: %1").arg(response["error"] || qsTr("Not found"));
                                            }
                                        } catch (e) {
                                            enabled = true;
                                            formLabel.text = qsTr("Error: Invalid response");
                                        }
                                    } else {
                                        enabled = true;
                                        formLabel.text = qsTr("Lookup failed (HTTP %1)").arg(request.status);
                                    }
                                }
                            }
                            request.open("GET", "https://psn.flipscreen.games/search.php?username=%1".arg(encodeURIComponent(username)));
                            request.send();
                            enabled = false;
                        }
                    }
                }
            }
        }

        Connections {
            target: Chiaki

            function onPsnLoginAccountIdDone(accountId) {
                dialog.callback(accountId);
                submitting = false;
                dialog.close();
            }

            function onPsnLoginAccountIdError(error) {
                if(nativeLoginForm.visible)
                {
                    webView.visible = false;
                    nativeErrorLabel.text = error;
                    nativeErrorLabel.visible = true;
                    nativeErrorGrid.visible = true;
                }
                else
                {
                    errorHeader.visible = true;
                    errorLabel.text = error;
                    errorLabel.visible = true;
                    submitting = false;
                }
            }
        }
    }
}
