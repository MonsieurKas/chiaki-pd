import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Window

import org.streetpea.chiaking

import "controls" as C

Item {
    id: view

    readonly property var hostWindow: view.Window.window
    property bool sessionError: false
    property bool sessionLoading: true
    property list<Item> restoreFocusItems
    readonly property bool useSeparateMenuWindow: Chiaki.window.runtimeRendererBackend === 1
    readonly property int streamMenuHeight: 200
    readonly property bool streamStatsVisible: Chiaki.settings.showStreamStats && Chiaki.session && !(menuController.open || menuController.closing) && !sessionLoading && !sessionError && !(Chiaki.settings.audioVideoDisabled & 0x02)
    property int separateMenuX: 0
    property int separateMenuY: 0
    property int separateMenuWidth: 0
    property int separateStatsX: 0
    property int separateStatsY: 0
    property int separateStatsWidth: 0
    property int separateStatsHeight: 0
    property int separateDialogX: 0
    property int separateDialogY: 0
    property bool sessionStopDialogActive: false
    property bool sessionPinDialogActive: false
    readonly property bool streamMouseHudActive: Chiaki.window.streamMouseHudVisible && Chiaki.window.hasVideo && !sessionLoading && !sessionError && !menuController.open && !menuController.closing && !sessionStopDialogActive && !separateSessionStopWindow.visible && !sessionPinDialogActive && !separateSessionPinWindow.visible

    function grabInput(item) {
        Chiaki.window.grabInput();
        restoreFocusItems.push(hostWindow ? hostWindow.activeFocusItem : null);
        if (item)
            item.forceActiveFocus(Qt.TabFocusReason);
    }

    function releaseInput() {
        Chiaki.window.releaseInput();
        let item = restoreFocusItems.pop();
        if (item && item.visible)
            item.forceActiveFocus(Qt.TabFocusReason);
    }

    function updateSeparateMenuGeometry() {
        if (!hostWindow)
            return;
        const topLeft = view.mapToGlobal(0, 0);
        if (useSeparateMenuWindow) {
            separateMenuX = Math.round(topLeft.x);
            separateMenuY = Math.round(topLeft.y + view.height - streamMenuHeight);
            separateMenuWidth = Math.round(view.width);
            separateStatsX = Math.round(topLeft.x);
            separateStatsY = Math.round(topLeft.y);
            separateStatsWidth = Math.round(view.width);
            separateStatsHeight = Math.round(view.height);
        }
    }

    function updateSeparateDialogGeometry(width, height) {
        if (!useSeparateMenuWindow || !hostWindow)
            return;
        separateDialogX = Math.round(hostWindow.x + (hostWindow.width - width) / 2);
        separateDialogY = Math.round(hostWindow.y + (hostWindow.height - height) / 2);
    }

    function updateOverlayInteractionActive() {
        Chiaki.window.setOverlayInteractionActive(
            streamMouseHudActive ||
            menuController.open ||
            menuController.closing ||
            sessionStopDialogActive ||
            separateSessionStopWindow.visible ||
            sessionPinDialogActive ||
            separateSessionPinWindow.visible
        );
    }

    onStreamMouseHudActiveChanged: updateOverlayInteractionActive()

    StackView.onActivating: {
        Chiaki.window.keepVideo = true;
        sessionError = false;
        errorTitleLabel.text = "";
        errorTextLabel.text = "";
        sessionLoading = !(Chiaki.window.loadingTransitionComplete || (Chiaki.settings.audioVideoDisabled & 0x02));
    }
    StackView.onDeactivated: {
        Chiaki.window.keepVideo = false;
        Chiaki.window.setStreamMouseHudBounds(0, 0, 0, 0);
    }
    Component.onDestruction: {
        if (Chiaki.window)
            Chiaki.window.setStreamMouseHudBounds(0, 0, 0, 0);
    }

    Component.onCompleted: {
        updateSeparateMenuGeometry();
        updateOverlayInteractionActive();
        Chiaki.window.setStatsOverlayActive(streamStatsVisible);
    }
    onStreamStatsVisibleChanged: {
        if (Chiaki.window)
            Chiaki.window.setStatsOverlayActive(streamStatsVisible);
    }
    onWidthChanged: updateSeparateMenuGeometry()
    onHeightChanged: updateSeparateMenuGeometry()
    onUseSeparateMenuWindowChanged: updateSeparateMenuGeometry()

    Connections {
        target: view.hostWindow
        function onXChanged() { view.updateSeparateMenuGeometry() }
        function onYChanged() { view.updateSeparateMenuGeometry() }
        function onWidthChanged() { view.updateSeparateMenuGeometry() }
        function onHeightChanged() { view.updateSeparateMenuGeometry() }
        function onVisibilityChanged() { view.updateSeparateMenuGeometry() }
    }

    QtObject {
        id: menuController
        property bool closing: false
        property bool open: false

        property real lastToggleTime: 0
        function toggle() {
            var now = Date.now();
            if (now - lastToggleTime < 200)
                return;
            lastToggleTime = now;
            if (open)
                close();
            else {
                if (useSeparateMenuWindow) {
                    view.updateSeparateMenuGeometry();
                    view.grabInput(null);
                }
                open = true;
            }
            view.updateOverlayInteractionActive();
        }

        function close() {
            if (!open || closing)
                return;
            closing = true;
            open = false;
            view.releaseInput();
            view.updateOverlayInteractionActive();
        }
    }

    Rectangle {
        id: loadingView
        anchors.fill: parent
        color: "#05070C"
        opacity: sessionError || sessionLoading || (Chiaki.settings.audioVideoDisabled & 0x02) ? 1.0 : 0.0
        visible: opacity

        Behavior on opacity { NumberAnimation { duration: 250 } }

        // Artifact-free GPU-filtered radial volumetric aura
        Image {
            readonly property string glowHex: sessionError ? "#E11D48" : "#0070F3"
            width: Math.min(parent.width, parent.height) * 0.85
            height: width
            anchors.centerIn: parent
            smooth: true
            sourceSize: Qt.size(256, 256)
            source: "data:image/svg+xml;utf8," + encodeURIComponent(
                "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 256 256'>" +
                "<defs><radialGradient id='g' cx='50%' cy='50%' r='50%'>" +
                "<stop offset='0%' stop-color='" + glowHex + "' stop-opacity='0.22'/>" +
                "<stop offset='50%' stop-color='" + glowHex + "' stop-opacity='0.06'/>" +
                "<stop offset='100%' stop-color='" + glowHex + "' stop-opacity='0'/>" +
                "</radialGradient></defs><rect width='256' height='256' fill='url(#g)'/></svg>")
        }

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 20

            // DualSense Orbital Loader
            Item {
                id: spinner
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 84
                Layout.preferredHeight: 84
                visible: sessionLoading

                Rectangle {
                    anchors.fill: parent
                    radius: 42
                    color: "transparent"
                    border.width: 2
                    border.color: "#1AFFFFFF"
                }

                Item {
                    anchors.fill: parent
                    RotationAnimation on rotation {
                        from: 0; to: 360
                        duration: 1150
                        loops: Animation.Infinite
                        running: sessionLoading
                    }

                    Rectangle {
                        width: 14
                        height: 14
                        radius: 7
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: -6
                        color: "#38BDF8"
                    }

                    Rectangle {
                        width: 8
                        height: 8
                        radius: 4
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: -3
                        color: "#6366F1"
                        opacity: 0.75
                    }
                }

                Rectangle {
                    width: 48
                    height: 48
                    radius: 24
                    anchors.centerIn: parent
                    color: "#180EA5E9"
                    border.width: 1
                    border.color: "#4438BDF8"

                    Text {
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: 2
                        text: "▶"
                        font.pixelSize: 16
                        color: "#7DD3FC"
                    }
                }
            }

            Label {
                Layout.alignment: Qt.AlignHCenter
                visible: sessionLoading
                text: (Chiaki.session && Chiaki.session.host && !Chiaki.settings.streamerMode)
                    ? qsTr("Connecting to %1").arg(Chiaki.session.host)
                    : qsTr("Starting Remote Play Stream...")
                font.pixelSize: 22
                font.bold: true
                color: "#F8FAFC"
            }

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                visible: sessionLoading
                radius: 14
                color: "#0EFFFFFF"
                border.width: 1
                border.color: "#1CFFFFFF"
                implicitWidth: loadingHintLabel.implicitWidth + 32
                implicitHeight: loadingHintLabel.implicitHeight + 20

                Label {
                    id: loadingHintLabel
                    anchors.centerIn: parent
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: 13
                    color: "#94A3B8"
                    text: {
                        if(Chiaki.settings.dpadTouchEnabled)
                        {
                            if(Chiaki.settings.audioVideoDisabled == 0x01)
                                qsTr("Audio Disabled in settings\n") + qsTr("Press %1 to open stream menu").arg(Chiaki.controllers.length ? Chiaki.settings.stringForStreamMenuShortcut() : "Ctrl+O") + "\n" + qsTr("Press %1 to toggle between regular dpad and dpad touch").arg(Chiaki.settings.stringForDpadShortcut())
                            else
                                qsTr("Press %1 to open stream menu").arg(Chiaki.controllers.length ? Chiaki.settings.stringForStreamMenuShortcut() : "Ctrl+O") + "\n" + qsTr("Press %1 to toggle between regular dpad and dpad touch").arg(Chiaki.settings.stringForDpadShortcut())
                        }
                        else
                        {
                            if(Chiaki.settings.audioVideoDisabled == 0x01)
                                qsTr("Audio Disabled in settings\n") + qsTr("Press %1 to open stream menu").arg(Chiaki.controllers.length ? Chiaki.settings.stringForStreamMenuShortcut() : "Ctrl+O")
                            else
                                qsTr("Press %1 to open stream menu").arg(Chiaki.controllers.length ? Chiaki.settings.stringForStreamMenuShortcut() : "Ctrl+O")
                        }
                    }
                }
            }

            Label {
                id: audioVideoDisabledTitleLabel
                Layout.alignment: Qt.AlignHCenter
                text: (Chiaki.settings.audioVideoDisabled & 0x01) ? qsTr("Audio and Video Disabled") : qsTr("Video Disabled")
                font.pixelSize: 24
                font.bold: true
                color: "#F8FAFC"
                visible: !sessionLoading && !sessionError && (Chiaki.settings.audioVideoDisabled & 0x02)
            }

            Label {
                id: audioVideoDisabledTextLabel
                Layout.alignment: Qt.AlignHCenter
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: 16
                color: "#94A3B8"
                text: (Chiaki.settings.audioVideoDisabled & 0x01) ? qsTr("You have disabled audio and video in your settings.\nTo re-enable change Audio/Video to Audio and Video Enabled in the General tab of the settings.") : qsTr("You have disabled video in your settings.\nTo re-enable change Audio/Video to Audio and Video Enabled in the General tab of the settings.")
                visible: !sessionLoading && !sessionError && (Chiaki.settings.audioVideoDisabled & 0x02)
            }

            Label {
                id: errorTitleLabel
                Layout.alignment: Qt.AlignHCenter
                font.pixelSize: 24
                font.bold: true
                color: "#FDA4AF"
                visible: text
                onVisibleChanged: if (visible) view.grabInput(errorTitleLabel)
                Keys.onReturnPressed: root.showMainView()
                Keys.onEscapePressed: root.showMainView()
            }

            Label {
                id: errorTextLabel
                Layout.alignment: Qt.AlignHCenter
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: 16
                color: "#CBD5E1"
                visible: text
            }
        }
    }

    ColumnLayout {
        id: cantDisplayMessage
        anchors.centerIn: parent
        opacity: Chiaki.window.hasVideo && Chiaki.session && Chiaki.session.cantDisplay ? 1.0 : 0.0
        visible: opacity
        spacing: 30

        Behavior on opacity { NumberAnimation { duration: 250 } }

        onVisibleChanged: {
            if (visible) {
                menuController.close();
                view.grabInput(goToHomeButton);
            } else {
                view.releaseInput();
            }
        }

        Label {
            Layout.alignment: Qt.AlignCenter
            text: qsTr("The screen contains content that can't be displayed using Remote Play.")
        }

        Button {
            id: goToHomeButton
            Layout.alignment: Qt.AlignCenter
            Layout.preferredHeight: 60
            text: qsTr("Go to Home Screen")
            Material.background: activeFocus ? parent.Material.accent : undefined
            Material.roundedScale: Material.SmallScale
            onClicked: Chiaki.sessionGoHome()
            Keys.onReturnPressed: clicked()
            Keys.onEscapePressed: clicked()
        }
    }

    RoundButton {
        anchors {
            right: parent.right
            top: parent.top
            margins: 40
        }
        icon.source: "qrc:/icons/discover-off-24px.svg"
        icon.width: 50
        icon.height: 50
        padding: 20
        checked: true
        opacity: networkIndicatorTimer.running ? 0.7 : 0.0
        visible: opacity
        Material.background: Material.accent

        Behavior on opacity { NumberAnimation { duration: 400 } }

        Timer {
            id: networkIndicatorTimer
            running: Chiaki.session?.averagePacketLoss > (Chiaki.settings.wifiDroppedNotif * 0.01)
            interval: 400
        }
    }

    Component {
        id: streamStatsContent
        Item {
            id: streamStatsContentRoot
            anchors.fill: parent
            ColumnLayout {
                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                    rightMargin: 5
                }

                Label {
                    Layout.alignment: Qt.AlignRight
                    text: "Mbps"
                    font.pixelSize: 18
                    visible: Chiaki.session ? true : false

                    Label {
                        anchors {
                            right: parent.left
                            baseline: parent.baseline
                            rightMargin: 5
                        }
                        text: parent.visible ? Chiaki.session.measuredBitrate.toFixed(1) : ""
                        color: Material.accent
                        font.bold: true
                        font.pixelSize: 28
                    }
                }

                Label {
                    Layout.alignment: Qt.AlignRight
                    text: qsTr("queue depth avg")
                    font.pixelSize: 15
                    opacity: Chiaki.session ? 1 : 0
                    visible: opacity > 0

                    Behavior on opacity { NumberAnimation { duration: 250 } }

                    Label {
                        anchors {
                            right: parent.left
                            baseline: parent.baseline
                            rightMargin: 5
                        }
                        text: parent.visible ? Chiaki.window.queueDepthAverage.toFixed(1) : ""
                        font.bold: true
                        color: "#90caf9"
                        font.pixelSize: 18
                    }
                }

                Label {
                    Layout.alignment: Qt.AlignRight
                    text: qsTr("pending frame age")
                    font.pixelSize: 15
                    opacity: Chiaki.session ? 1 : 0
                    visible: opacity > 0

                    Behavior on opacity { NumberAnimation { duration: 250 } }

                    Label {
                        anchors {
                            right: parent.left
                            baseline: parent.baseline
                            rightMargin: 5
                        }
                        text: parent.visible ? qsTr("%1 ms").arg((Chiaki.window.pendingFrameAge * 1000.0).toFixed(0)) : ""
                        font.bold: true
                        color: "#90caf9"
                        font.pixelSize: 18
                    }
                }

                Label {
                    Layout.alignment: Qt.AlignRight
                    id: statsPacketLossLabel
                    text: qsTr("packet loss")
                    font.pixelSize: 15
                    opacity: Chiaki.session ? 1 : 0
                    visible: opacity > 0

                    Behavior on opacity { NumberAnimation { duration: 250 } }

                    Label {
                        anchors {
                            right: parent.left
                            baseline: parent.baseline
                            rightMargin: 5
                        }
                        text: parent.visible ? "%1<font size=\"1\">%</font>".arg((((Chiaki.session && isFinite(Chiaki.session.averagePacketLoss)) ? Chiaki.session.averagePacketLoss : 0) * 100).toFixed(1)) : ""
                        font.bold: true
                        color: "#ef9a9a"
                        font.pixelSize: 18
                    }
                }

                Label {
                    Layout.alignment: Qt.AlignRight
                    text: qsTr("dropped frames")
                    font.pixelSize: 15
                    opacity: Chiaki.session ? 1 : 0
                    visible: opacity > 0

                    Behavior on opacity { NumberAnimation { duration: 250 } }

                    Label {
                        id: statsDroppedFramesLabel
                        anchors {
                            right: parent.left
                            baseline: parent.baseline
                            rightMargin: 5
                        }
                        text: parent.visible ? Chiaki.window.droppedFrames : ""
                        color: "#ef9a9a"
                        font.bold: true
                        font.pixelSize: 18
                    }
                }

                Label {
                    Layout.alignment: Qt.AlignRight
                    text: qsTr("lost frames")
                    font.pixelSize: 15
                    opacity: Chiaki.session ? 1 : 0
                    visible: opacity > 0

                    Behavior on opacity { NumberAnimation { duration: 250 } }

                    Label {
                        anchors {
                            right: parent.left
                            baseline: parent.baseline
                            rightMargin: 5
                        }
                        text: parent.visible ? ((Chiaki.session && isFinite(Chiaki.session.framesLost)) ? Chiaki.session.framesLost : 0) : ""
                        color: "#ef9a9a"
                        font.bold: true
                        font.pixelSize: 18
                    }
                }
            }
        }
    }

    Component {
        id: menuContentComponent

        Item {
            property Item initialFocusItem: closeButton
            anchors.fill: parent

            component InlineDockPill: ToolButton {
                id: pillBtn
                property bool danger: false
                padding: 0
                leftPadding: 14
                rightPadding: 14
                implicitHeight: 42
                font.pixelSize: 13
                font.weight: (checked || activeFocus) ? Font.DemiBold : Font.Medium

                background: Rectangle {
                    radius: 12
                    color: {
                        if (pillBtn.danger) return (pillBtn.hovered || pillBtn.activeFocus) ? "#E11D48" : "#26F43F5E";
                        if (pillBtn.activeFocus) return "#0EA5E9";
                        if (pillBtn.checked) return "#2638BDF8";
                        return pillBtn.hovered ? "#1EFFFFFF" : "#0EFFFFFF";
                    }
                    border.width: 1
                    border.color: {
                        if (pillBtn.danger) return (pillBtn.hovered || pillBtn.activeFocus) ? "#FDA4AF" : "#55F43F5E";
                        if (pillBtn.activeFocus) return "#7DD3FC";
                        if (pillBtn.checked) return "#6638BDF8";
                        return pillBtn.hovered ? "#30FFFFFF" : "#18FFFFFF";
                    }
                }

                contentItem: RowLayout {
                    spacing: 6

                    Image {
                        visible: pillBtn.icon.source.toString().length > 0
                        source: pillBtn.icon.source
                        width: 16
                        height: 16
                        sourceSize: Qt.size(16, 16)
                        Layout.alignment: Qt.AlignVCenter
                    }

                    Text {
                        text: pillBtn.text
                        font: pillBtn.font
                        color: {
                            if (!pillBtn.enabled) return "#475569";
                            if (pillBtn.danger && !pillBtn.hovered && !pillBtn.activeFocus) return "#FDA4AF";
                            if (pillBtn.checked || pillBtn.activeFocus) return "#FFFFFF";
                            return "#E2E8F0";
                        }
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }

            // Floating Obsidian Glass Control Center Dock
            Rectangle {
                anchors {
                    fill: parent
                    leftMargin: 24
                    rightMargin: 24
                    topMargin: 16
                    bottomMargin: 20
                }
                radius: 22
                color: "#EB080C16"
                border.width: 1
                border.color: "#2CFFFFFF"

                Rectangle {
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        topMargin: 1
                        leftMargin: 28
                        rightMargin: 28
                    }
                    height: 1
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.5; color: "#4438BDF8" }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: 22
                        rightMargin: 22
                        topMargin: 16
                        bottomMargin: 16
                    }
                    spacing: 10

                    InlineDockPill {
                        id: closeButton
                        danger: true
                        text: "×  " + qsTr("End")
                        down: activeFocus
                        onClicked: {
                            if (Chiaki.session)
                                Chiaki.window.close();
                            else
                                root.showMainView();
                        }
                        KeyNavigation.right: volumeSlider
                        Keys.onReturnPressed: clicked()
                        Keys.onEscapePressed: menuController.close()
                    }

                    Rectangle {
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: 36
                        color: "#1AFFFFFF"
                    }

                    ColumnLayout {
                        spacing: 4
                        Layout.alignment: Qt.AlignVCenter

                        Slider {
                            id: volumeSlider
                            Layout.alignment: Qt.AlignHCenter
                            orientation: Qt.Vertical
                            from: 0
                            to: 128
                            Layout.preferredHeight: 82
                            stepSize: 1
                            value: Chiaki.settings.audioVolume
                            onMoved: Chiaki.settings.audioVolume = value
                            KeyNavigation.left: closeButton
                            KeyNavigation.right: muteButton
                            Keys.onEscapePressed: menuController.close()
                        }

                        Label {
                            Layout.alignment: Qt.AlignHCenter
                            font.pixelSize: 11
                            font.bold: true
                            color: "#94A3B8"
                            text: ((volumeSlider.value / 128.0) * 100).toFixed(0) + "%"
                        }
                    }

                    InlineDockPill {
                        id: muteButton
                        text: qsTr("Mic")
                        checkable: true
                        enabled: Chiaki.session && Chiaki.session.connected
                        checked: Chiaki.session && !Chiaki.session.muted
                        onToggled: Chiaki.session.muted = !Chiaki.session.muted
                        KeyNavigation.left: volumeSlider
                        KeyNavigation.right: zoomButton
                        Keys.onReturnPressed: toggled()
                        Keys.onEscapePressed: menuController.close()
                    }

                    InlineDockPill {
                        id: zoomButton
                        text: qsTr("Zoom")
                        checkable: true
                        checked: Chiaki.window.videoMode == ChiakiWindow.VideoMode.Zoom
                        onToggled: Chiaki.window.videoMode = Chiaki.window.videoMode == ChiakiWindow.VideoMode.Zoom ? ChiakiWindow.VideoMode.Normal : ChiakiWindow.VideoMode.Zoom
                        KeyNavigation.left: muteButton
                        KeyNavigation.right: Chiaki.window.videoMode == ChiakiWindow.VideoMode.Zoom ? zoomFactor : stretchButton
                        Keys.onReturnPressed: toggled()
                        Keys.onEscapePressed: menuController.close()
                    }

                    ColumnLayout {
                        spacing: 4
                        visible: Chiaki.window.videoMode == ChiakiWindow.VideoMode.Zoom
                        Layout.alignment: Qt.AlignVCenter

                        Slider {
                            id: zoomFactor
                            Layout.alignment: Qt.AlignHCenter
                            orientation: Qt.Vertical
                            from: -1
                            to: 4
                            Layout.preferredHeight: 82
                            stepSize: 0.01
                            value: Chiaki.window.ZoomFactor
                            onMoved: {
                                Chiaki.window.ZoomFactor = value
                                Chiaki.settings.sZoomFactor = value
                            }
                        }

                        Label {
                            Layout.alignment: Qt.AlignHCenter
                            font.pixelSize: 11
                            color: "#94A3B8"
                            text: {
                                if(zoomFactor.value === -1)
                                    return qsTr("Auto");
                                if(zoomFactor.value >= 0)
                                    return (zoomFactor.value + 1).toFixed(2) + "x";
                                return zoomFactor.value.toFixed(2) + "x";
                            }
                        }
                    }

                    InlineDockPill {
                        id: stretchButton
                        text: qsTr("Stretch")
                        checkable: true
                        checked: Chiaki.window.videoMode == ChiakiWindow.VideoMode.Stretch
                        onToggled: Chiaki.window.videoMode = Chiaki.window.videoMode == ChiakiWindow.VideoMode.Stretch ? ChiakiWindow.VideoMode.Normal : ChiakiWindow.VideoMode.Stretch
                        KeyNavigation.left: Chiaki.window.videoMode == ChiakiWindow.VideoMode.Zoom ? zoomFactor : zoomButton
                        KeyNavigation.right: defaultButton
                        Keys.onReturnPressed: toggled()
                        Keys.onEscapePressed: menuController.close()
                    }

                    Rectangle {
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: 36
                        color: "#1AFFFFFF"
                    }

                    InlineDockPill {
                        id: defaultButton
                        text: qsTr("Default")
                        checkable: true
                        checked: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.Default
                        onToggled: {
                            Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.Default
                            Chiaki.settings.videoPreset = ChiakiWindow.VideoPreset.Default
                        }
                        KeyNavigation.left: stretchButton
                        KeyNavigation.right: highQualityButton
                        Keys.onReturnPressed: toggled()
                        Keys.onEscapePressed: menuController.close()
                    }

                    InlineDockPill {
                        id: highQualityButton
                        text: qsTr("HQ")
                        checkable: true
                        checked: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.HighQuality
                        onToggled: {
                            Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.HighQuality
                            Chiaki.settings.videoPreset = ChiakiWindow.VideoPreset.HighQuality
                        }
                        KeyNavigation.left: defaultButton
                        KeyNavigation.right: highQualitySpatialButton
                        Keys.onReturnPressed: toggled()
                        Keys.onEscapePressed: menuController.close()
                    }

                    InlineDockPill {
                        id: highQualitySpatialButton
                        text: qsTr("Spatial")
                        checkable: true
                        checked: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.HighQualitySpatial
                        onToggled: {
                            Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.HighQualitySpatial
                            Chiaki.settings.videoPreset = ChiakiWindow.VideoPreset.HighQualitySpatial
                        }
                        KeyNavigation.left: highQualityButton
                        KeyNavigation.right: highQualityAdvancedSpatialButton
                        Keys.onReturnPressed: toggled()
                        Keys.onEscapePressed: menuController.close()
                    }

                    InlineDockPill {
                        id: highQualityAdvancedSpatialButton
                        text: qsTr("Adv Spatial")
                        checkable: true
                        checked: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.HighQualityAdvancedSpatial
                        onToggled: {
                            Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.HighQualityAdvancedSpatial
                            Chiaki.settings.videoPreset = ChiakiWindow.VideoPreset.HighQualityAdvancedSpatial
                        }
                        KeyNavigation.left: highQualitySpatialButton
                        KeyNavigation.right: customButton
                        Keys.onReturnPressed: toggled()
                        Keys.onEscapePressed: menuController.close()
                    }

                    InlineDockPill {
                        id: customButton
                        text: qsTr("Custom")
                        checkable: true
                        checked: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.Custom
                        onToggled: {
                            Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.Custom
                            Chiaki.settings.videoPreset = ChiakiWindow.VideoPreset.Custom
                        }
                        KeyNavigation.left: highQualityAdvancedSpatialButton
                        KeyNavigation.right: displaySettingsButton
                        Keys.onReturnPressed: toggled()
                        Keys.onEscapePressed: menuController.close()
                    }

                    InlineDockPill {
                        id: displaySettingsButton
                        text: qsTr("Display")
                        checkable: false
                        icon.source: "qrc:/icons/settings-20px.svg"
                        onClicked: root.openDisplaySettings()
                        KeyNavigation.left: customButton
                        KeyNavigation.right: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.Custom ? placeboSettingsButton : displaySettingsButton
                        Keys.onReturnPressed: {
                            menuController.close();
                            clicked();
                        }
                        Keys.onEscapePressed: menuController.close()
                    }

                    InlineDockPill {
                        id: placeboSettingsButton
                        text: qsTr("Renderer")
                        icon.source: "qrc:/icons/settings-20px.svg"
                        checkable: false
                        onClicked: root.openPlaceboSettings()
                        KeyNavigation.left: displaySettingsButton
                        visible: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.Custom
                        Keys.onReturnPressed: {
                            menuController.close();
                            clicked();
                        }
                        Keys.onEscapePressed: menuController.close()
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        visible: Boolean(Chiaki.session)
                        radius: 14
                        color: "#0CFFFFFF"
                        border.width: 1
                        border.color: "#18FFFFFF"
                        Layout.preferredHeight: 92
                        Layout.preferredWidth: Math.max(210, inlineStatsCol.implicitWidth + 30)

                        ColumnLayout {
                            id: inlineStatsCol
                            anchors.centerIn: parent
                            spacing: 4

                            RowLayout {
                                Layout.alignment: Qt.AlignRight
                                spacing: 6

                                Label {
                                    text: (menuView.visible && Chiaki.session) ? Chiaki.session.measuredBitrate.toFixed(1) : "0.0"
                                    color: "#38BDF8"
                                    font.bold: true
                                    font.pixelSize: 24
                                }
                                Label {
                                    text: "Mbps"
                                    font.pixelSize: 13
                                    color: "#94A3B8"
                                    Layout.alignment: Qt.AlignBaseline
                                }
                            }

                            Label {
                                id: consoleNameLabel
                                Layout.alignment: Qt.AlignRight
                                font.pixelSize: 12
                                color: "#CBD5E1"
                                text: {
                                    if (!menuView.visible || !Chiaki.session) return "";
                                    const hostText = Chiaki.settings.streamerMode ? "hidden" : Chiaki.session.host;
                                    return Chiaki.session.connected ? hostText : qsTr("Connecting to %1").arg(hostText);
                                }
                            }

                            RowLayout {
                                Layout.alignment: Qt.AlignRight
                                spacing: 12

                                Label {
                                    font.pixelSize: 12
                                    color: "#94A3B8"
                                    text: menuView.visible ? qsTr("Loss: %1%").arg((((Chiaki.session && isFinite(Chiaki.session.averagePacketLoss)) ? Chiaki.session.averagePacketLoss : 0) * 100).toFixed(1)) : ""
                                }

                                Label {
                                    id: droppedFramesLabel
                                    visible: menuView.visible && Chiaki.window.droppedFrames > 0
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: "#FDA4AF"
                                    text: menuView.visible ? qsTr("Drops: %1").arg(Chiaki.window.droppedFrames) : ""
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Floating Obsidian Spatial Glass Mouse-Move HUD Pill
    Rectangle {
        id: streamMouseHud
        z: 50
        anchors {
            top: parent.top
            topMargin: 16
            horizontalCenter: parent.horizontalCenter
        }
        width: hudRow.implicitWidth + 16
        height: 46
        radius: 23
        color: "#EC080C16"
        border.width: 1
        border.color: "#34FFFFFF"
        opacity: view.streamMouseHudActive ? 1.0 : 0.0
        visible: opacity > 0.001

        Behavior on opacity {
            NumberAnimation {
                duration: 150
                easing.type: Easing.OutCubic
            }
        }

        function syncBounds() {
            if (Chiaki.window)
                Chiaki.window.setStreamMouseHudBounds(x, y, width, height);
        }

        Component.onCompleted: syncBounds()
        onVisibleChanged: syncBounds()
        onXChanged: syncBounds()
        onYChanged: syncBounds()
        onWidthChanged: syncBounds()
        onHeightChanged: syncBounds()

        Rectangle {
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                topMargin: 1
                leftMargin: 22
                rightMargin: 22
            }
            height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: "#4838BDF8" }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        component HudPillButton: Rectangle {
            id: hudBtn
            property string text: ""
            property bool accent: false
            property bool danger: false
            signal clicked()

            implicitWidth: hudBtnLabel.implicitWidth + 28
            implicitHeight: 34
            Layout.preferredHeight: 34
            radius: 17
            scale: hudBtnMouse.pressed ? 0.96 : 1.0
            Behavior on scale { NumberAnimation { duration: 80 } }

            color: {
                if (hudBtn.danger)
                    return hudBtnMouse.containsMouse ? "#E11D48" : "#22F43F5E";
                if (hudBtn.accent)
                    return hudBtnMouse.containsMouse ? "#2838BDF8" : "#1A0EA5E9";
                return hudBtnMouse.containsMouse ? "#22FFFFFF" : "#0DFFFFFF";
            }
            border.width: 1
            border.color: {
                if (hudBtn.danger)
                    return hudBtnMouse.containsMouse ? "#FDA4AF" : "#55F43F5E";
                if (hudBtn.accent)
                    return hudBtnMouse.containsMouse ? "#7DD3FC" : "#5538BDF8";
                return hudBtnMouse.containsMouse ? "#38FFFFFF" : "#16FFFFFF";
            }

            Label {
                id: hudBtnLabel
                anchors.centerIn: parent
                text: hudBtn.text
                font.pixelSize: 13
                font.weight: Font.DemiBold
                color: {
                    if (hudBtn.danger)
                        return hudBtnMouse.containsMouse ? "#FFFFFF" : "#FDA4AF";
                    if (hudBtn.accent)
                        return hudBtnMouse.containsMouse ? "#FFFFFF" : "#BAE6FD";
                    return hudBtnMouse.containsMouse ? "#FFFFFF" : "#E2E8F0";
                }
            }

            MouseArea {
                id: hudBtnMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: hudBtn.clicked()
            }
        }

        RowLayout {
            id: hudRow
            anchors.centerIn: parent
            spacing: 8

            HudPillButton {
                accent: Chiaki.window.isFullScreen
                text: Chiaki.window.isFullScreen ? ("⤢  " + qsTr("Exit Fullscreen")) : ("⤢  " + qsTr("Fullscreen"))
                onClicked: Chiaki.window.toggleFullScreen()
            }

            Rectangle {
                Layout.preferredWidth: 1
                Layout.preferredHeight: 20
                color: "#1EFFFFFF"
            }

            HudPillButton {
                text: "☰  " + qsTr("Menu")
                onClicked: {
                    Chiaki.window.hideStreamMouseHud();
                    menuController.toggle();
                }
            }

            Rectangle {
                Layout.preferredWidth: 1
                Layout.preferredHeight: 20
                color: "#1EFFFFFF"
            }

            HudPillButton {
                danger: true
                text: "×  " + qsTr("Exit")
                onClicked: {
                    Chiaki.window.hideStreamMouseHud();
                    if (Chiaki.session)
                        Chiaki.window.close();
                    else
                        root.showMainView();
                }
            }
        }
    }

    Item {
        id: menuView
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        height: streamMenuHeight
        y: menuController.open ? parent.height - height : parent.height
        visible: !useSeparateMenuWindow && (menuController.open || menuController.closing)
        enabled: !useSeparateMenuWindow && menuController.open
        onVisibleChanged: {
            if (visible)
                view.grabInput(inlineMenuContent.item ? inlineMenuContent.item.initialFocusItem : null);
        }

        Behavior on y {
            NumberAnimation {
                id: inlineMenuAnimation
                duration: 250
                onRunningChanged: {
                    if (!running && !menuController.open) {
                        menuController.closing = false;
                        view.updateOverlayInteractionActive();
                    }
                }
            }
        }

        Loader {
            id: inlineMenuContent
            anchors.fill: parent
            active: !useSeparateMenuWindow
            sourceComponent: menuContentComponent
        }
    }

    StreamMenuWindow {
        id: separateMenuWindow
        transientParent: view.hostWindow
        x: separateMenuX
        y: menuController.open ? separateMenuY : separateMenuY + streamMenuHeight
        width: separateMenuWidth > 0 ? separateMenuWidth : view.width
        height: streamMenuHeight
        open: useSeparateMenuWindow && menuController.open
        closing: useSeparateMenuWindow && menuController.closing
        onCloseRequested: menuController.close()
        onDisplaySettingsRequested: {
            menuController.close();
            root.openDisplaySettings();
        }
        onPlaceboSettingsRequested: {
            menuController.close();
            root.openPlaceboSettings();
        }
        onMainViewRequested: root.showMainView()
        onCloseAnimationFinished: {
            if (view.hostWindow)
                view.hostWindow.requestActivate();
            menuController.closing = false;
            view.updateOverlayInteractionActive();
        }
    }

    Popup {
        id: sessionStopDialog
        property int closeAction: 0
        parent: Overlay.overlay
        x: Math.round((root.width - width) / 2)
        y: Math.round((root.height - height) / 2)
        modal: true
        padding: 32

        background: Rectangle {
            radius: 22
            color: "#F20B101D"
            border.width: 1
            border.color: "#2CFFFFFF"

            Rectangle {
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    topMargin: 1
                    leftMargin: 28
                    rightMargin: 28
                }
                height: 1
                color: "#38FFFFFF"
            }
        }

        onAboutToShow: {
            closeAction = 0;
            sessionStopDialogActive = true;
            view.updateOverlayInteractionActive();
        }
        onClosed: {
            view.releaseInput();
            sessionStopDialogActive = false;
            view.updateOverlayInteractionActive();
            if (closeAction)
                Chiaki.stopSession(closeAction == 1);
        }

        ColumnLayout {
            spacing: 12

            Label {
                Layout.alignment: Qt.AlignCenter
                text: qsTr("Disconnect Session")
                font.bold: true
                font.pixelSize: 22
                color: "#F8FAFC"
            }

            Label {
                Layout.alignment: Qt.AlignCenter
                text: qsTr("Do you want your PlayStation to enter Rest Mode?")
                font.pixelSize: 15
                color: "#94A3B8"
            }

            RowLayout {
                Layout.topMargin: 18
                Layout.alignment: Qt.AlignCenter
                spacing: 16

                C.Button {
                    id: sleepButton
                    primary: true
                    Layout.preferredWidth: 190
                    Layout.preferredHeight: 52
                    text: qsTr("Rest Mode")
                    font.pixelSize: 15
                    KeyNavigation.right: noButton
                    Keys.onReturnPressed: clicked()
                    Keys.onEscapePressed: sessionStopDialog.close()
                    onVisibleChanged: if (visible) view.grabInput(sleepButton)
                    onClicked: {
                        sessionStopDialog.closeAction = 1;
                        sessionStopDialog.close();
                    }
                }

                C.Button {
                    id: noButton
                    Layout.preferredWidth: 190
                    Layout.preferredHeight: 52
                    text: qsTr("Keep Awake")
                    font.pixelSize: 15
                    KeyNavigation.left: sleepButton
                    Keys.onReturnPressed: clicked()
                    Keys.onEscapePressed: sessionStopDialog.close()
                    onClicked: {
                        sessionStopDialog.closeAction = 2;
                        sessionStopDialog.close();
                    }
                }
            }
        }
    }

    Window {
        id: separateSessionStopWindow
        property int closeAction: 0
        readonly property int dialogWidth: 500
        readonly property int dialogHeight: 220
        visible: false
        flags: Qt.Dialog | Qt.FramelessWindowHint
        color: "transparent"
        transientParent: view.hostWindow
        modality: Qt.ApplicationModal
        x: separateDialogX
        y: separateDialogY
        width: dialogWidth
        height: dialogHeight

        onVisibleChanged: {
            if (visible) {
                closeAction = 0;
                view.updateSeparateDialogGeometry(width, height);
                requestActivate();
                view.grabInput(separateSleepButton);
            } else {
                view.releaseInput();
                if (closeAction)
                    Chiaki.stopSession(closeAction === 1);
            }
            view.updateOverlayInteractionActive();
        }

        Rectangle {
            anchors.fill: parent
            radius: 22
            color: "#F20B101D"
            border.color: "#2CFFFFFF"
            border.width: 1

            Rectangle {
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    topMargin: 1
                    leftMargin: 28
                    rightMargin: 28
                }
                height: 1
                color: "#38FFFFFF"
            }
        }

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 12

            Label {
                Layout.alignment: Qt.AlignCenter
                text: qsTr("Disconnect Session")
                font.bold: true
                font.pixelSize: 22
                color: "#F8FAFC"
            }

            Label {
                Layout.alignment: Qt.AlignCenter
                text: qsTr("Do you want your PlayStation to enter Rest Mode?")
                font.pixelSize: 15
                color: "#94A3B8"
            }

            RowLayout {
                Layout.topMargin: 16
                Layout.alignment: Qt.AlignCenter
                spacing: 16

                C.Button {
                    id: separateSleepButton
                    primary: true
                    Layout.preferredWidth: 190
                    Layout.preferredHeight: 52
                    text: qsTr("Rest Mode")
                    font.pixelSize: 15
                    KeyNavigation.right: separateNoButton
                    Keys.onReturnPressed: clicked()
                    Keys.onEscapePressed: separateSessionStopWindow.visible = false
                    onClicked: {
                        separateSessionStopWindow.closeAction = 1;
                        separateSessionStopWindow.visible = false;
                    }
                }

                C.Button {
                    id: separateNoButton
                    Layout.preferredWidth: 190
                    Layout.preferredHeight: 52
                    text: qsTr("Keep Awake")
                    font.pixelSize: 15
                    KeyNavigation.left: separateSleepButton
                    Keys.onReturnPressed: clicked()
                    Keys.onEscapePressed: separateSessionStopWindow.visible = false
                    onClicked: {
                        separateSessionStopWindow.closeAction = 2;
                        separateSessionStopWindow.visible = false;
                    }
                }
            }
        }
    }

    Dialog {
        id: sessionPinDialog
        parent: Overlay.overlay
        x: Math.round((root.width - width) / 2)
        y: Math.round((root.height - height) / 2)
        title: qsTr("Console Login PIN")
        modal: true
        closePolicy: Popup.NoAutoClose
        standardButtons: Dialog.Ok | Dialog.Cancel
        onAboutToShow: {
            standardButton(Dialog.Ok).enabled = Qt.binding(function() {
                return pinField.acceptableInput;
            });
            view.grabInput(pinField);
            sessionPinDialogActive = true;
            view.updateOverlayInteractionActive();
        }
        onClosed: {
            view.releaseInput();
            sessionPinDialogActive = false;
            view.updateOverlayInteractionActive();
        }
        onAccepted: Chiaki.enterPin(pinField.text)
        onRejected: Chiaki.stopSession(false)
        Material.roundedScale: Material.MediumScale

        TextField {
            id: pinField
            echoMode: Chiaki.settings.streamerMode ? TextInput.Password : TextInput.Normal
            implicitWidth: 200
            validator: RegularExpressionValidator { regularExpression: /[0-9]{4}/ }
            Keys.onReturnPressed: {
                if(sessionPinDialog.standardButton(Dialog.Ok).enabled)
                    sessionPinDialog.standardButton(Dialog.Ok).clicked()
            }
        }
    }

    Window {
        id: separateSessionPinWindow
        readonly property int dialogWidth: 360
        readonly property int dialogHeight: 220
        visible: false
        flags: Qt.Dialog | Qt.FramelessWindowHint
        color: "transparent"
        transientParent: view.hostWindow
        modality: Qt.ApplicationModal
        x: separateDialogX
        y: separateDialogY
        width: dialogWidth
        height: dialogHeight

        onVisibleChanged: {
            if (visible) {
                separatePinField.text = "";
                view.updateSeparateDialogGeometry(width, height);
                requestActivate();
                view.grabInput(separatePinField);
            } else {
                view.releaseInput();
            }
            view.updateOverlayInteractionActive();
        }

        Rectangle {
            anchors.fill: parent
            radius: 12
            color: Material.background
            border.color: "#666666"
            border.width: 1
        }

        ColumnLayout {
            anchors {
                fill: parent
                margins: 24
            }

            Label {
                Layout.alignment: Qt.AlignCenter
                text: qsTr("Console Login PIN")
                font.bold: true
                font.pixelSize: 24
            }

            TextField {
                id: separatePinField
                Layout.topMargin: 20
                Layout.fillWidth: true
                echoMode: Chiaki.settings.streamerMode ? TextInput.Password : TextInput.Normal
                validator: RegularExpressionValidator { regularExpression: /[0-9]{4}/ }
                Keys.onReturnPressed: if (acceptableInput) separatePinOkButton.clicked()
                Keys.onEscapePressed: separateSessionPinWindow.visible = false
            }

            RowLayout {
                Layout.topMargin: 20
                Layout.alignment: Qt.AlignRight
                spacing: 16

                Button {
                    text: qsTr("Cancel")
                    Keys.onReturnPressed: clicked()
                    onClicked: {
                        separateSessionPinWindow.visible = false;
                        Chiaki.stopSession(false);
                    }
                }

                Button {
                    id: separatePinOkButton
                    text: qsTr("OK")
                    enabled: separatePinField.acceptableInput
                    Keys.onReturnPressed: clicked()
                    onClicked: {
                        const pin = separatePinField.text;
                        separateSessionPinWindow.visible = false;
                        Chiaki.enterPin(pin);
                    }
                }
            }
        }
    }

    Timer {
        id: closeTimer
        interval: 2000
        onTriggered: root.showMainView()
    }

    Connections {
        target: Chiaki

        function onSessionChanged() {
            if (!Chiaki.session) {
                if (errorTitleLabel.text)
                    closeTimer.start();
                else
                    root.showMainView();
            } else {
                sessionError = false;
                errorTitleLabel.text = "";
                errorTextLabel.text = "";
                sessionLoading = !(Chiaki.window.loadingTransitionComplete || (Chiaki.settings.audioVideoDisabled & 0x02));
            }
        }

        function onSessionError(title, text) {
            sessionError = true;
            sessionLoading = false;
            errorTitleLabel.text = title;
            errorTextLabel.text = text;
            closeTimer.start();
        }

        function onSessionPinDialogRequested() {
            if (sessionPinDialog.opened || separateSessionPinWindow.visible)
                return;
            menuController.close();
            if (useSeparateMenuWindow)
                separateSessionPinWindow.visible = true;
            else
                sessionPinDialog.open();
            Chiaki.window.requestOverlayUpdate();
        }

        function onSessionStopDialogRequested() {
            if (sessionStopDialog.opened || separateSessionStopWindow.visible)
                return;
            menuController.close();
            if (useSeparateMenuWindow)
                separateSessionStopWindow.visible = true;
            else
                sessionStopDialog.open();
            Chiaki.window.requestOverlayUpdate();
        }
    }

    Connections {
        target: Chiaki.window

        function onLoadingTransitionCompleteChanged() {
            if (Chiaki.window.loadingTransitionComplete) {
                sessionLoading = false;
                Chiaki.window.noteLoadingTransitionComplete();
                Chiaki.window.requestOverlayUpdate();
            } else if (Chiaki.session) {
                sessionLoading = !(Chiaki.settings.audioVideoDisabled & 0x02);
            }
        }

        function onMenuRequested() {
            if (sessionPinDialog.opened || sessionStopDialog.opened || separateSessionPinWindow.visible || separateSessionStopWindow.visible)
                return;
            menuController.toggle();
            Chiaki.window.requestOverlayUpdate();
        }
    }
    Connections {
        target: Chiaki

        function onSessionChanged() {
            if (!Chiaki.session)
                menuController.close();
        }
    }
    Connections {
        target: Chiaki.session

        function onConnectedChanged() {
            if (Chiaki.settings.audioVideoDisabled & 0x02)
                sessionLoading = false;
        }
    }
}
