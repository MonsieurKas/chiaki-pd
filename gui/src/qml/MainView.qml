import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material

import org.chiaki.pd

import "controls" as C

Pane {
    id: consolePane
    padding: 0

    readonly property var selectedHost: (hostsView.currentItem && hostsView.currentItem.visible) ? hostsView.currentItem.hostData : null
    readonly property bool hasVisibleHost: selectedHost !== null
    readonly property int visibleHostCount: {
        let count = 0;
        if (Chiaki.hosts) {
            for (let i = 0; i < Chiaki.hosts.length; ++i) {
                if (Chiaki.hosts[i] && Chiaki.hosts[i].display)
                    count++;
            }
        }
        return count;
    }
    readonly property bool selectedIsStandby: selectedHost !== null && selectedHost.state == "standby"
    readonly property bool selectedIsPsn: selectedHost !== null && Boolean(selectedHost.duid) && !selectedHost.discovered

    readonly property string ambientMode: {
        if (!selectedHost) return "cobalt";
        if (selectedIsPsn) return "sky";
        if (selectedIsStandby) return "amber";
        return "cobalt";
    }

    readonly property string activeResolutionLabel: {
        const resMap = ["Auto", "360p", "540p", "720p", "1080p"];
        return (resMap[Chiaki.settings.resolutionLocalPS5] || "1080p") + " · " + (Chiaki.settings.fpsLocalPS5 || 60) + " FPS";
    }

    readonly property string activeBitrateCodecLabel: {
        const br = Chiaki.settings.bitrateLocalPS5 > 0
            ? Math.round(Chiaki.settings.bitrateLocalPS5 / 1000) + " Mbps"
            : "Auto";
        const codecs = ["H.264", "H.265", "H.265 HDR"];
        const codec = codecs[Chiaki.settings.codecLocalPS5] || "H.265";
        return br + " · " + codec;
    }

    readonly property var quickUpscalerOptions: [
        { label: qsTr("RTX VSR (NVIDIA AI)"), shortLabel: "RTX VSR", preset: 5, upscaler: 15 },
        { label: qsTr("FSRCNNX 16 (Neural HQ)"), shortLabel: "FSRCNNX 16", preset: 5, upscaler: 13 },
        { label: qsTr("FSRCNNX 8 (Neural Fast)"), shortLabel: "FSRCNNX 8", preset: 5, upscaler: 12 },
        { label: qsTr("NIS (NVIDIA Image Scaling)"), shortLabel: "NIS", preset: 5, upscaler: 14 },
        { label: qsTr("FSR (AMD FidelityFX)"), shortLabel: "FSR", preset: 5, upscaler: 11 },
        { label: qsTr("Native (High Quality)"), shortLabel: "Native", preset: 2, upscaler: 9 },
        { label: qsTr("EwaLanczosSharpest"), shortLabel: "EwaLanczosSharpest", preset: 5, upscaler: 10 },
        { label: qsTr("EwaLanczosSharp"), shortLabel: "EwaLanczosSharp", preset: 5, upscaler: 9 },
        { label: qsTr("EwaLanczos"), shortLabel: "EwaLanczos", preset: 5, upscaler: 8 },
        { label: qsTr("Lanczos"), shortLabel: "Lanczos", preset: 5, upscaler: 7 },
        { label: qsTr("Catmull Rom"), shortLabel: "Catmull Rom", preset: 5, upscaler: 6 },
        { label: qsTr("Gaussian"), shortLabel: "Gaussian", preset: 5, upscaler: 5 },
        { label: qsTr("Bicubic"), shortLabel: "Bicubic", preset: 5, upscaler: 4 },
        { label: qsTr("Oversample"), shortLabel: "Oversample", preset: 5, upscaler: 3 },
        { label: qsTr("Bilinear"), shortLabel: "Bilinear", preset: 5, upscaler: 2 },
        { label: qsTr("Nearest"), shortLabel: "Nearest", preset: 5, upscaler: 1 },
        { label: qsTr("Custom Shader"), shortLabel: "Custom", preset: 5, upscaler: 0 }
    ]

    readonly property var quickUpscalerLabels: [
        qsTr("RTX VSR (NVIDIA AI)"),
        qsTr("FSRCNNX 16 (Neural HQ)"),
        qsTr("FSRCNNX 8 (Neural Fast)"),
        qsTr("NIS (NVIDIA Image Scaling)"),
        qsTr("FSR (AMD FidelityFX)"),
        qsTr("Native (High Quality)"),
        qsTr("EwaLanczosSharpest"),
        qsTr("EwaLanczosSharp"),
        qsTr("EwaLanczos"),
        qsTr("Lanczos"),
        qsTr("Catmull Rom"),
        qsTr("Gaussian"),
        qsTr("Bicubic"),
        qsTr("Oversample"),
        qsTr("Bilinear"),
        qsTr("Nearest"),
        qsTr("Custom Shader")
    ]

    readonly property int quickUpscalerCurrentIndex: {
        if (Chiaki.settings.videoPreset === 5) {
            for (let i = 0; i < quickUpscalerOptions.length; ++i) {
                if (quickUpscalerOptions[i].preset === 5 && quickUpscalerOptions[i].upscaler === Chiaki.settings.placeboUpscaler)
                    return i;
            }
            return 0;
        }
        if (Chiaki.settings.videoPreset === 4)
            return 1;
        if (Chiaki.settings.videoPreset === 3)
            return 2;
        return 5;
    }

    readonly property string activeUpscalerLabel: {
        const targets = ["Auto", "1080p", "2K QHD", "4K UHD"];
        const target = targets[Chiaki.settings.upscaleTarget] || "Auto";
        const opt = quickUpscalerOptions[quickUpscalerCurrentIndex];
        return (opt ? opt.shortLabel : "Native") + " → " + target;
    }

    readonly property string activeRendererLabel: {
        const backend = Chiaki.settings.rendererBackend === 1 ? "OpenGL" : "Vulkan";
        const sync = Chiaki.settings.vSyncEnabled ? (Chiaki.settings.rendererBackend === 1 ? "VSync" : "MAILBOX") : "Uncapped";
        return backend + " · " + sync;
    }

    readonly property string activeControllerLabel: {
        if (!Chiaki.controllers || Chiaki.controllers.length === 0)
            return qsTr("Keyboard & Mouse");
        for (let i = 0; i < Chiaki.controllers.length; ++i) {
            if (Chiaki.controllers[i].dualSenseEdge) return qsTr("DualSense Edge");
            if (Chiaki.controllers[i].dualSense) return qsTr("DualSense Connected");
            if (Chiaki.controllers[i].playStation) return qsTr("PlayStation Controller");
            if (Chiaki.controllers[i].handheld) return qsTr("Handheld Controller");
        }
        return Chiaki.controllers.length === 1
            ? qsTr("Gamepad Connected")
            : qsTr("%1 Gamepads").arg(Chiaki.controllers.length);
    }

    function applyQuickUpscalerOption(index) {
        const opt = quickUpscalerOptions[index];
        if (!opt)
            return;
        Chiaki.settings.autoOptimizeEnabled = false;
        Chiaki.settings.placeboUpscaler = opt.upscaler;
        Chiaki.settings.videoPreset = opt.preset;
        Chiaki.window.videoPreset = opt.preset === 5
            ? ChiakiWindow.VideoPreset.Custom
            : ChiakiWindow.VideoPreset.HighQuality;
    }

    readonly property string activeProfileName: Chiaki.settings.currentProfile ? Chiaki.settings.currentProfile : ""
    readonly property string defaultProfileDisplayLabel: Chiaki.settings.defaultProfileLabel && Chiaki.settings.defaultProfileLabel.length > 0
        ? Chiaki.settings.defaultProfileLabel
        : qsTr("Default")
    readonly property string activeProfileLabel: activeProfileName.length > 0 ? activeProfileName : defaultProfileDisplayLabel
    readonly property var userProfiles: {
        const list = [];
        const raw = Chiaki.settings.profiles || [];
        for (let i = 0; i < raw.length; ++i) {
            const p = raw[i];
            if (p === "create new profile")
                continue;
            const isDefault = (p === "default");
            list.push({
                key: isDefault ? "" : p,
                label: isDefault ? defaultProfileDisplayLabel : p,
                isDefault: isDefault
            });
        }
        return list;
    }

    function profileAvatarColor(name) {
        if (!name || name.length === 0)
            return "#0EA5E9";
        const palette = ["#6366F1", "#10B981", "#F59E0B", "#EC4899", "#8B5CF6", "#14B8A6", "#3B82F6"];
        let hash = 0;
        for (let i = 0; i < name.length; ++i)
            hash = ((hash << 5) - hash + name.charCodeAt(i)) | 0;
        return palette[Math.abs(hash) % palette.length];
    }

    function profileInitial(label) {
        if (!label || label.length === 0)
            return "U";
        return label.charAt(0).toUpperCase();
    }

    function validateProfileName(rawName, isEditing, editingKey) {
        const name = (rawName || "").trim();
        const editingDefault = Boolean(isEditing && editingKey === "");
        if (editingDefault && (name.length === 0 || name.toLowerCase() === "default"))
            return "";
        if (name.length === 0)
            return qsTr("Enter a profile name.");
        if (name.length > 32)
            return qsTr("Keep the name under 32 characters.");
        if (name.indexOf("/") !== -1 || name.indexOf("\\") !== -1)
            return qsTr("Name cannot contain / or \\.");
        const lower = name.toLowerCase();
        if (lower === "create new profile" || (!editingDefault && lower === "default"))
            return qsTr("That name is reserved.");
        if (!editingDefault && defaultProfileDisplayLabel.toLowerCase() === lower)
            return qsTr("A profile with that name already exists.");
        for (let i = 0; i < userProfiles.length; ++i) {
            const entry = userProfiles[i];
            if (entry.isDefault)
                continue;
            if (isEditing && !editingDefault && entry.key === editingKey)
                continue;
            if (entry.key.toLowerCase() === lower)
                return qsTr("A profile with that name already exists.");
        }
        return "";
    }

    function selectFirstVisibleHost() {
        for (let i = 0; i < hostsView.count; ++i) {
            if (Chiaki.hosts[i] && Chiaki.hosts[i].display) {
                hostsView.currentIndex = i;
                return;
            }
        }
        hostsView.currentIndex = -1;
    }

    function stepVisibleHost(delta) {
        if (hostsView.count === 0)
            return;
        let idx = hostsView.currentIndex;
        if (idx < 0 || idx >= hostsView.count)
            idx = 0;
        for (let step = 0; step < hostsView.count; ++step) {
            idx = (idx + delta + hostsView.count) % hostsView.count;
            if (Chiaki.hosts[idx] && Chiaki.hosts[idx].display) {
                hostsView.currentIndex = idx;
                return;
            }
        }
    }

    // Obsidian void canvas with artifact-free GPU-interpolated SVG radial lighting
    background: Item {
        clip: true

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#060B17" }
                GradientStop { position: 0.55; color: "#050914" }
                GradientStop { position: 1.0; color: "#040711" }
            }
        }

        // Top-left diffused atmospheric light (shifts with console state)
        Image {
            readonly property string glowHex: consolePane.ambientMode === "amber" ? "#D97706"
                : (consolePane.ambientMode === "sky" ? "#0EA5E9" : "#0070F3")
            width: Math.max(parent.width, parent.height) * 0.95
            height: width
            x: parent.width * 0.28 - width * 0.5
            y: parent.height * 0.24 - height * 0.5
            smooth: true
            sourceSize: Qt.size(256, 256)
            source: "data:image/svg+xml;utf8," + encodeURIComponent(
                "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 256 256'>" +
                "<defs><radialGradient id='g' cx='50%' cy='50%' r='50%'>" +
                "<stop offset='0%' stop-color='" + glowHex + "' stop-opacity='0.20'/>" +
                "<stop offset='42%' stop-color='" + glowHex + "' stop-opacity='0.07'/>" +
                "<stop offset='100%' stop-color='" + glowHex + "' stop-opacity='0'/>" +
                "</radialGradient></defs><rect width='256' height='256' fill='url(#g)'/></svg>")
        }

        // Bottom-right indigo counterbalance light
        Image {
            width: Math.max(parent.width, parent.height) * 0.85
            height: width
            x: parent.width * 0.84 - width * 0.5
            y: parent.height * 0.80 - height * 0.5
            smooth: true
            sourceSize: Qt.size(256, 256)
            source: "data:image/svg+xml;utf8," + encodeURIComponent(
                "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 256 256'>" +
                "<defs><radialGradient id='g' cx='50%' cy='50%' r='50%'>" +
                "<stop offset='0%' stop-color='#6366F1' stop-opacity='0.16'/>" +
                "<stop offset='45%' stop-color='#38BDF8' stop-opacity='0.05'/>" +
                "<stop offset='100%' stop-color='#6366F1' stop-opacity='0'/>" +
                "</radialGradient></defs><rect width='256' height='256' fill='url(#g)'/></svg>")
        }

        // Hairline top edge highlight
        Rectangle {
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
            }
            height: 1
            color: "#16FFFFFF"
        }
    }

    StackView.onActivated: {
        forceActiveFocus(Qt.TabFocusReason);
        if (hostsView.currentIndex < 0 && hostsView.count > 0)
            selectFirstVisibleHost();
        if(!Chiaki.autoConnect && !root.initialAsk && !Chiaki.window.directStream)
        {
            root.initialAsk = true;
            if(Chiaki.settings.addSteamShortcutAsk && (typeof Chiaki.createSteamShortcut === "function"))
                root.showRemindDialog(qsTr("Official Steam artwork + controller layout"), qsTr("Would you like to either create a new non-Steam game for Chiaki-pd\nor update an existing non-Steam game with the official artwork and controller layout?") + "\n\n" + qsTr("(Note: If you select no now and want to do this later, click the button or press R3 from the main menu.)"), false, () => root.showSteamShortcutDialog(true));
            else if(Chiaki.settings.remotePlayAsk)
            {
                if(!Chiaki.settings.psnRefreshToken || !Chiaki.settings.psnAuthToken || !Chiaki.settings.psnAuthTokenExpiry || !Chiaki.settings.psnAccountId)
                    root.showRemindDialog(qsTr("Remote Play via PSN"), qsTr("Would you like to connect to PSN?\nThis enables:\n- Automatic registration\n- Playing outside of your home network without port forwarding?") + "\n\n" + qsTr("(Note: If you select no now and want to do this later, go to the Config section of the settings.)"), true, () => root.showPSNTokenDialog(false));
                else
                    Chiaki.settings.remotePlayAsk = false;
            }
        }
    }

    Keys.onLeftPressed: stepVisibleHost(-1)
    Keys.onRightPressed: stepVisibleHost(1)
    Keys.onUpPressed: stepVisibleHost(-1)
    Keys.onDownPressed: stepVisibleHost(1)
    Keys.onMenuPressed: settingsRailBtn.clicked()
    Keys.onReturnPressed: if (hostsView.currentItem && hostsView.currentItem.visible) hostsView.currentItem.connectToHost()
    Keys.onYesPressed: if (hostsView.currentItem && hostsView.currentItem.visible) hostsView.currentItem.wakeUpHost()
    Keys.onNoPressed: if (hostsView.currentItem && hostsView.currentItem.visible) hostsView.currentItem.deleteHost()
    Keys.onEscapePressed: root.showConfirmDialog(qsTr("Quit"), qsTr("Are you sure you want to quit?"), () => Qt.quit())
    Keys.onPressed: (event) => {
        if (event.modifiers)
            return;
        switch (event.key) {
        case Qt.Key_PageUp:
            if (hostsView.currentItem && hostsView.currentItem.visible) hostsView.currentItem.setConsolePin();
            event.accepted = true;
            break;
        case Qt.Key_PageDown:
            if (Chiaki.settings.psnAuthToken) Chiaki.refreshPsnToken();
            event.accepted = true;
            break;
        case Qt.Key_F1:
            if (typeof Chiaki.createSteamShortcut === "function") root.showSteamShortcutDialog(false);
            event.accepted = true;
            break;
        case Qt.Key_F2:
            root.showAddConsoleDialog();
            event.accepted = true;
            break;
        case Qt.Key_Delete:
        case Qt.Key_Backspace:
            if (hostsView.currentItem && hostsView.currentItem.visible)
                hostsView.currentItem.deleteHost();
            event.accepted = true;
            break;
        }
    }

    component RailButton: Item {
        id: railBtn
        property string tooltipText: ""
        property string glyphText: ""
        property string iconSource: ""
        property bool active: false
        property bool accent: false
        property bool danger: false
        property bool pulseDot: false
        property color pulseColor: "#10B981"
        signal clicked()

        Layout.alignment: Qt.AlignHCenter
        Layout.preferredWidth: 44
        Layout.preferredHeight: 44

        Rectangle {
            width: 3
            height: 22
            radius: 2
            x: -12
            anchors.verticalCenter: parent.verticalCenter
            color: "#38BDF8"
            visible: railBtn.active
        }

        Rectangle {
            anchors.fill: parent
            radius: 14
            scale: railMouse.pressed ? 0.94 : 1.0
            Behavior on scale { NumberAnimation { duration: 90 } }

            color: {
                if (railBtn.danger) return railMouse.containsMouse ? "#38F43F5E" : "#14F43F5E";
                if (railBtn.active) return "#2238BDF8";
                if (railBtn.accent) return railMouse.containsMouse ? "#280EA5E9" : "#140EA5E9";
                return railMouse.containsMouse ? "#1CFFFFFF" : "#0BFFFFFF";
            }
            border.width: 1
            border.color: {
                if (railBtn.danger) return railMouse.containsMouse ? "#88FDA4AF" : "#2CF43F5E";
                if (railBtn.active) return "#6638BDF8";
                if (railBtn.accent) return railMouse.containsMouse ? "#7738BDF8" : "#3338BDF8";
                return railMouse.containsMouse ? "#30FFFFFF" : "#14FFFFFF";
            }

            Image {
                anchors.centerIn: parent
                width: 22
                height: 22
                sourceSize: Qt.size(22, 22)
                source: railBtn.iconSource
                visible: railBtn.iconSource.length > 0
                opacity: railBtn.active || railMouse.containsMouse ? 1.0 : 0.78
            }

            Text {
                anchors.centerIn: parent
                text: railBtn.glyphText
                font.pixelSize: 19
                font.weight: Font.Medium
                color: {
                    if (railBtn.danger) return "#FDA4AF";
                    if (railBtn.active) return "#7DD3FC";
                    return railMouse.containsMouse ? "#F8FAFC" : "#CBD5E1";
                }
                visible: railBtn.iconSource.length === 0
            }

            Rectangle {
                width: 8
                height: 8
                radius: 4
                anchors {
                    top: parent.top
                    right: parent.right
                    topMargin: 6
                    rightMargin: 6
                }
                color: railBtn.pulseColor
                visible: railBtn.pulseDot
            }
        }

        Rectangle {
            z: 99
            visible: railMouse.containsMouse && railBtn.tooltipText.length > 0
            anchors {
                left: parent.right
                leftMargin: 12
                verticalCenter: parent.verticalCenter
            }
            radius: 9
            color: "#F00B101D"
            border.width: 1
            border.color: "#2EFFFFFF"
            implicitWidth: tipLabel.implicitWidth + 20
            implicitHeight: 32

            Label {
                id: tipLabel
                anchors.centerIn: parent
                text: railBtn.tooltipText
                font.pixelSize: 12
                font.weight: Font.Medium
                color: "#F8FAFC"
            }
        }

        MouseArea {
            id: railMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: railBtn.clicked()
        }
    }

    component SegPill: Rectangle {
        id: segPill
        property string text: ""
        property bool active: false
        signal clicked()

        Layout.fillWidth: true
        Layout.preferredHeight: 34
        radius: 10
        color: active ? "#2438BDF8" : (segMouse.containsMouse ? "#14FFFFFF" : "#08FFFFFF")
        border.width: 1
        border.color: active ? "#7738BDF8" : (segMouse.containsMouse ? "#28FFFFFF" : "#12FFFFFF")

        Label {
            anchors.centerIn: parent
            text: segPill.text
            font.pixelSize: 12
            font.weight: segPill.active ? Font.DemiBold : Font.Medium
            color: segPill.active ? "#F0F9FF" : (segMouse.containsMouse ? "#E2E8F0" : "#94A3B8")
        }

        MouseArea {
            id: segMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: segPill.clicked()
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // ============================================================
        // LEFT OBSIDIAN GLASS DOCK RAIL
        // ============================================================
        Rectangle {
            id: leftRail
            z: 20
            Layout.fillHeight: true
            Layout.preferredWidth: 68
            color: "#E0070A13"

            Rectangle {
                anchors {
                    top: parent.top
                    right: parent.right
                    bottom: parent.bottom
                }
                width: 1
                color: "#14FFFFFF"
            }

            ColumnLayout {
                anchors {
                    fill: parent
                    topMargin: 16
                    bottomMargin: 16
                }
                spacing: 10

                // Luminous Brand Emblem
                Item {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 44
                    Layout.bottomMargin: 8

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -5
                        radius: 19
                        color: "#220EA5E9"
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: 15
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "#38BDF8" }
                            GradientStop { position: 0.55; color: "#0070F3" }
                            GradientStop { position: 1.0; color: "#4338CA" }
                        }
                        border.width: 1
                        border.color: "#77FFFFFF"

                        Text {
                            anchors.centerIn: parent
                            anchors.horizontalCenterOffset: 2
                            text: "▶"
                            font.pixelSize: 18
                            color: "#FFFFFF"
                        }
                    }
                }

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 1
                    color: "#1AFFFFFF"
                    Layout.bottomMargin: 4
                }

                RailButton {
                    active: true
                    glyphText: "❖"
                    tooltipText: qsTr("PlayStation Hub")
                    onClicked: consolePane.forceActiveFocus(Qt.TabFocusReason)
                }

                RailButton {
                    glyphText: "+"
                    tooltipText: qsTr("Add PlayStation  (F2 / R3)")
                    onClicked: root.showAddConsoleDialog()
                }

                RailButton {
                    visible: Boolean(Chiaki.settings.psnAuthToken)
                    glyphText: "↻"
                    tooltipText: qsTr("Refresh PSN Hosts  (R1)")
                    onClicked: Chiaki.refreshPsnToken()
                }

                RailButton {
                    visible: typeof Chiaki.createSteamShortcut === "function"
                    glyphText: "⧉"
                    tooltipText: qsTr("Create Steam Shortcut  (F1 / L3)")
                    onClicked: root.showSteamShortcutDialog(false)
                }

                RailButton {
                    id: discoveryRailBtn
                    iconSource: "qrc:/icons/discover-" + (Chiaki.discoveryEnabled ? "" : "off-") + "24px.svg"
                    accent: Chiaki.discoveryEnabled
                    pulseDot: Chiaki.discoveryEnabled
                    pulseColor: "#10B981"
                    tooltipText: Chiaki.discoveryEnabled ? qsTr("Network Discovery: ON (click to pause)") : qsTr("Network Discovery: OFF (click to enable)")
                    onClicked: Chiaki.discoveryEnabled = !Chiaki.discoveryEnabled
                }

                Item { Layout.fillHeight: true }

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 1
                    color: "#1AFFFFFF"
                }

                RailButton {
                    id: settingsRailBtn
                    iconSource: "qrc:/icons/settings-20px.svg"
                    accent: true
                    tooltipText: qsTr("Settings  (Menu)")
                    onClicked: root.showSettingsDialog()
                }

                RailButton {
                    danger: true
                    glyphText: "×"
                    tooltipText: qsTr("Quit  (Esc)")
                    onClicked: Qt.quit()
                }
            }
        }

        // ============================================================
        // MAIN SPATIAL BENTO STAGE (CENTERED FOR ULTRA-CLEAN 2K/4K BALANCE)
        // ============================================================
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ColumnLayout {
                anchors {
                    top: parent.top
                    bottom: parent.bottom
                    horizontalCenter: parent.horizontalCenter
                    topMargin: 18
                    bottomMargin: 16
                }
                width: Math.min(parent.width - 56, 1520)
                spacing: 14

                // --------------------------------------------------------
                // TOP HEADER BAR
                // --------------------------------------------------------
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 14

                    ColumnLayout {
                        spacing: 3

                        Label {
                            text: qsTr("USER PROFILES")
                            font.pixelSize: 10
                            font.bold: true
                            font.letterSpacing: 1.8
                            color: "#38BDF8"
                        }

                        Rectangle {
                            id: profileHeaderTrigger
                            radius: 14
                            implicitHeight: 38
                            implicitWidth: Math.min(profileHeaderRow.implicitWidth + 18, 360)
                            color: profileSwitcherPopup.opened ? "#220EA5E9" : (profileHeaderMouse.containsMouse ? "#14FFFFFF" : "transparent")
                            border.width: 1
                            border.color: profileSwitcherPopup.opened ? "#6638BDF8" : (profileHeaderMouse.containsMouse ? "#28FFFFFF" : "transparent")

                            RowLayout {
                                id: profileHeaderRow
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 6
                                    rightMargin: 12
                                }
                                spacing: 10

                                Rectangle {
                                    Layout.preferredWidth: 28
                                    Layout.preferredHeight: 28
                                    radius: 14
                                    color: consolePane.profileAvatarColor(consolePane.activeProfileName)
                                    border.width: 1
                                    border.color: "#66FFFFFF"

                                    Label {
                                        anchors.centerIn: parent
                                        text: consolePane.profileInitial(consolePane.activeProfileLabel)
                                        font.pixelSize: 13
                                        font.bold: true
                                        color: "#FFFFFF"
                                    }
                                }

                                Label {
                                    Layout.fillWidth: true
                                    Layout.maximumWidth: 280
                                    text: consolePane.activeProfileLabel
                                    font.pixelSize: 22
                                    font.bold: true
                                    color: "#F8FAFC"
                                    elide: Text.ElideRight
                                }

                                Label {
                                    text: "▾"
                                    font.pixelSize: 14
                                    color: profileSwitcherPopup.opened ? "#7DD3FC" : "#94A3B8"
                                    rotation: profileSwitcherPopup.opened ? 180 : 0
                                    Behavior on rotation { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                                }
                            }

                            MouseArea {
                                id: profileHeaderMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (profileSwitcherPopup.opened)
                                        profileSwitcherPopup.close();
                                    else
                                        profileSwitcherPopup.openBelowTrigger();
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Live Controller Status Pill
                    Rectangle {
                        readonly property bool hasPad: Chiaki.controllers && Chiaki.controllers.length > 0
                        radius: 17
                        implicitHeight: 34
                        implicitWidth: padRow.implicitWidth + 26
                        color: hasPad ? "#1610B981" : "#0CFFFFFF"
                        border.width: 1
                        border.color: hasPad ? "#4510B981" : "#16FFFFFF"

                        RowLayout {
                            id: padRow
                            anchors.centerIn: parent
                            spacing: 8

                            Rectangle {
                                width: 8
                                height: 8
                                radius: 4
                                color: parent.parent.hasPad ? "#10B981" : "#64748B"
                            }

                            Label {
                                text: consolePane.activeControllerLabel
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                color: parent.parent.hasPad ? "#6EE7B7" : "#94A3B8"
                            }
                        }
                    }

                    // Donate (PayPal QR) Quick Pill
                    Rectangle {
                        radius: 17
                        implicitHeight: 34
                        implicitWidth: donatePillRow.implicitWidth + 26
                        color: donatePillMouse.containsMouse ? "#240EA5E9" : "#120EA5E9"
                        border.width: 1
                        border.color: donatePillMouse.containsMouse ? "#6638BDF8" : "#3038BDF8"

                        RowLayout {
                            id: donatePillRow
                            anchors.centerIn: parent
                            spacing: 8

                            Image {
                                width: 14
                                height: 14
                                sourceSize: Qt.size(14, 14)
                                smooth: true
                                source: "data:image/svg+xml;utf8," + encodeURIComponent(
                                    "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24'>" +
                                    "<path fill='#38BDF8' d='M12 21.35l-1.45-1.32C5.4 15.36 2 12.28 2 8.5 2 5.42 4.42 3 7.5 3c1.74 0 3.41.81 4.5 2.09C13.09 3.81 14.76 3 16.5 3 19.58 3 22 5.42 22 8.5c0 3.78-3.4 6.86-8.55 11.54L12 21.35z'/></svg>")
                            }

                            Label {
                                text: qsTr("Donate")
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                color: "#BAE6FD"
                            }
                        }

                        MouseArea {
                            id: donatePillMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: donateDialog.open()
                        }
                    }

                    // All Settings Quick Pill
                    Rectangle {
                        radius: 17
                        implicitHeight: 34
                        implicitWidth: hdrSetRow.implicitWidth + 26
                        color: hdrSetMouse.containsMouse ? "#1AFFFFFF" : "#0DFFFFFF"
                        border.width: 1
                        border.color: hdrSetMouse.containsMouse ? "#36FFFFFF" : "#18FFFFFF"

                        RowLayout {
                            id: hdrSetRow
                            anchors.centerIn: parent
                            spacing: 8

                            Image {
                                width: 15
                                height: 15
                                sourceSize: Qt.size(15, 15)
                                source: "qrc:/icons/settings-20px.svg"
                                opacity: 0.85
                            }

                            Label {
                                text: qsTr("All Settings")
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                color: "#E2E8F0"
                            }
                        }

                        MouseArea {
                            id: hdrSetMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.showSettingsDialog()
                        }
                    }
                }

                // --------------------------------------------------------
                // CENTERPIECE 2-COLUMN BENTO STAGE
                // --------------------------------------------------------
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 340
                    Layout.maximumHeight: 480
                    spacing: 18

                    // LEFT 64%: HERO CONSOLE SHOWCASE CARD
                    Rectangle {
                        id: heroCard
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 740
                        radius: 22
                        clip: true
                        color: "#E00A0F1C"
                        border.width: 1
                        border.color: hasVisibleHost ? "#26FFFFFF" : "#16FFFFFF"

                        // Smooth radial spotlight inside hero card (GPU-filtered SVG)
                        Image {
                            readonly property string glowHex: consolePane.ambientMode === "amber" ? "#F59E0B" : "#0EA5E9"
                            width: Math.max(parent.width * 0.72, 540)
                            height: width
                            x: 175 - width * 0.5
                            y: parent.height * 0.48 - height * 0.5
                            smooth: true
                            sourceSize: Qt.size(256, 256)
                            source: "data:image/svg+xml;utf8," + encodeURIComponent(
                                "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 256 256'>" +
                                "<defs><radialGradient id='g' cx='50%' cy='50%' r='50%'>" +
                                "<stop offset='0%' stop-color='" + glowHex + "' stop-opacity='0.22'/>" +
                                "<stop offset='48%' stop-color='" + glowHex + "' stop-opacity='0.06'/>" +
                                "<stop offset='100%' stop-color='" + glowHex + "' stop-opacity='0'/>" +
                                "</radialGradient></defs><rect width='256' height='256' fill='url(#g)'/></svg>")
                        }

                        // Specular top rim sheen
                        Rectangle {
                            anchors {
                                top: parent.top
                                left: parent.left
                                right: parent.right
                                topMargin: 1
                                leftMargin: 36
                                rightMargin: 36
                            }
                            height: 1
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: "transparent" }
                                GradientStop { position: 0.5; color: "#44FFFFFF" }
                                GradientStop { position: 1.0; color: "transparent" }
                            }
                        }

                        // POPULATED HERO CONTENT
                        RowLayout {
                            anchors {
                                fill: parent
                                leftMargin: 28
                                rightMargin: 28
                                topMargin: 22
                                bottomMargin: 22
                            }
                            spacing: 26
                            visible: hasVisibleHost

                            // Console Pedestal Visual
                            Item {
                                Layout.preferredWidth: 212
                                Layout.fillHeight: true

                                Rectangle {
                                    width: 192
                                    height: 192
                                    radius: 96
                                    anchors.centerIn: parent
                                    anchors.verticalCenterOffset: -12
                                    color: "#09FFFFFF"
                                    border.width: 1
                                    border.color: "#14FFFFFF"
                                }

                                Rectangle {
                                    width: 148
                                    height: 148
                                    radius: 74
                                    anchors.centerIn: parent
                                    anchors.verticalCenterOffset: -12
                                    color: selectedIsStandby ? "#16F59E0B" : "#140EA5E9"
                                    border.width: 1
                                    border.color: selectedIsStandby ? "#44F59E0B" : "#3A38BDF8"
                                }

                                Image {
                                    anchors.centerIn: parent
                                    anchors.verticalCenterOffset: -14
                                    width: 136
                                    height: 122
                                    fillMode: Image.PreserveAspectFit
                                    source: selectedHost
                                        ? ("image://svg/console-ps" + (selectedHost.ps5 ? "5" : "4") + (selectedHost.state == "standby" ? "#light_standby" : "#light_on"))
                                        : ""
                                    sourceSize: Qt.size(136, 122)
                                }

                                Rectangle {
                                    anchors {
                                        bottom: parent.bottom
                                        horizontalCenter: parent.horizontalCenter
                                        bottomMargin: 6
                                    }
                                    radius: 10
                                    color: "#CC070A12"
                                    border.width: 1
                                    border.color: "#22FFFFFF"
                                    implicitWidth: hwTagLabel.implicitWidth + 22
                                    implicitHeight: 26

                                    Label {
                                        id: hwTagLabel
                                        anchors.centerIn: parent
                                        text: {
                                            if (!selectedHost) return "";
                                            const gen = selectedHost.ps5 ? "PLAYSTATION 5" : "PLAYSTATION 4";
                                            const mode = selectedHost.duid ? "PSN CLOUD" : (selectedHost.discovered ? "LAN DIRECT" : "MANUAL");
                                            return gen + "  •  " + mode;
                                        }
                                        font.pixelSize: 10
                                        font.bold: true
                                        font.letterSpacing: 1.2
                                        color: "#94A3B8"
                                    }
                                }
                            }

                            // Hero Details & Actions
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 14

                                RowLayout {
                                    spacing: 10

                                    Rectangle {
                                        radius: 12
                                        implicitWidth: heroStatusRow.implicitWidth + 22
                                        implicitHeight: 28
                                        color: selectedIsPsn ? "#1F0EA5E9" : (selectedIsStandby ? "#26F59E0B" : "#1F10B981")
                                        border.width: 1
                                        border.color: selectedIsPsn ? "#6638BDF8" : (selectedIsStandby ? "#66F59E0B" : "#6610B981")

                                        RowLayout {
                                            id: heroStatusRow
                                            anchors.centerIn: parent
                                            spacing: 7

                                            Rectangle {
                                                width: 8
                                                height: 8
                                                radius: 4
                                                color: selectedIsPsn ? "#38BDF8" : (selectedIsStandby ? "#F59E0B" : "#10B981")

                                                SequentialAnimation on opacity {
                                                    loops: Animation.Infinite
                                                    running: consolePane.visible && hasVisibleHost
                                                    NumberAnimation { from: 1.0; to: 0.35; duration: 950; easing.type: Easing.InOutSine }
                                                    NumberAnimation { from: 0.35; to: 1.0; duration: 950; easing.type: Easing.InOutSine }
                                                }
                                            }

                                            Label {
                                                text: {
                                                    if (!selectedHost) return "";
                                                    if (selectedHost.duid)
                                                        return selectedHost.discovered ? qsTr("AUTO REGISTER") : qsTr("PSN REMOTE");
                                                    if (selectedHost.state == "ready") return qsTr("ONLINE · READY");
                                                    if (selectedHost.state == "standby") return qsTr("REST MODE");
                                                    return selectedHost.state ? selectedHost.state.toUpperCase() : qsTr("DETECTED");
                                                }
                                                font.pixelSize: 11
                                                font.bold: true
                                                font.letterSpacing: 1.0
                                                color: selectedIsPsn ? "#7DD3FC" : (selectedIsStandby ? "#FCD34D" : "#6EE7B7")
                                            }
                                        }
                                    }

                                    Rectangle {
                                        visible: selectedHost && Boolean(selectedHost.mac)
                                        radius: 12
                                        implicitWidth: regLabel.implicitWidth + 18
                                        implicitHeight: 28
                                        color: "#0FFFFFFF"
                                        border.width: 1
                                        border.color: "#1AFFFFFF"

                                        Label {
                                            id: regLabel
                                            anchors.centerIn: parent
                                            text: (selectedHost && selectedHost.registered) ? qsTr("REGISTERED") : qsTr("UNREGISTERED")
                                            font.pixelSize: 11
                                            font.bold: true
                                            font.letterSpacing: 0.8
                                            color: (selectedHost && selectedHost.registered) ? "#CBD5E1" : "#FBBF24"
                                        }
                                    }

                                    Rectangle {
                                        id: autoOptimizePill
                                        readonly property bool isActive: Chiaki.settings.autoOptimizeEnabled
                                        radius: 12
                                        implicitWidth: autoPillLbl.implicitWidth + 22
                                        implicitHeight: 28
                                        color: {
                                            if (autoPillMouse.containsMouse)
                                                return isActive ? "#380EA5E9" : "#2E0070F3";
                                            return isActive ? "#260EA5E9" : "#1A0070F3";
                                        }
                                        border.width: 1
                                        border.color: (autoPillMouse.containsMouse || isActive) ? "#9938BDF8" : "#6638BDF8"

                                        Label {
                                            id: autoPillLbl
                                            anchors.centerIn: parent
                                            text: autoOptimizePill.isActive ? qsTr("✦  AUTO · ON") : qsTr("✦  AUTO")
                                            font.pixelSize: 11
                                            font.bold: true
                                            font.letterSpacing: 0.9
                                            color: autoOptimizePill.isActive ? "#E0F2FE" : "#7DD3FC"
                                        }

                                        MouseArea {
                                            id: autoPillMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (typeof root.beginAutoOptimize === "function")
                                                    root.beginAutoOptimize(hostsView.currentIndex, consolePane);
                                            }
                                        }
                                    }
                                }

                                Label {
                                    Layout.fillWidth: true
                                    text: selectedHost ? (selectedHost.name ? selectedHost.name : (selectedHost.ps5 ? "PlayStation 5" : "PlayStation 4")) : ""
                                    font.pixelSize: 34
                                    font.bold: true
                                    color: "#F8FAFC"
                                    elide: Text.ElideRight
                                }

                                Label {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    font.pixelSize: 14
                                    color: "#8899B5"
                                    text: {
                                        if (!selectedHost) return "";
                                        let parts = [];
                                        if (selectedHost.address)
                                            parts.push(Chiaki.settings.streamerMode ? "IP hidden" : selectedHost.address);
                                        if (selectedHost.mac)
                                            parts.push("ID " + (Chiaki.settings.streamerMode ? "hidden" : selectedHost.mac));
                                        return parts.join("   •   ");
                                    }
                                }

                                // Running Game Badge
                                RowLayout {
                                    spacing: 10
                                    visible: selectedHost && !selectedHost.duid && selectedHost.discovered && (Boolean(selectedHost.app) || Boolean(selectedHost.titleId))

                                    Rectangle {
                                        radius: 10
                                        color: "#1638BDF8"
                                        border.width: 1
                                        border.color: "#3838BDF8"
                                        implicitWidth: runningRow.implicitWidth + 20
                                        implicitHeight: 30
                                        visible: selectedHost && Boolean(selectedHost.app)

                                        RowLayout {
                                            id: runningRow
                                            anchors.centerIn: parent
                                            spacing: 8

                                            Label {
                                                text: qsTr("NOW PLAYING")
                                                font.pixelSize: 10
                                                font.bold: true
                                                font.letterSpacing: 1.0
                                                color: "#7DD3FC"
                                            }

                                            Label {
                                                text: (selectedHost && selectedHost.app) ? selectedHost.app : ""
                                                font.pixelSize: 13
                                                font.weight: Font.DemiBold
                                                color: "#F8FAFC"
                                            }
                                        }
                                    }

                                    Rectangle {
                                        radius: 10
                                        color: "#0CFFFFFF"
                                        border.width: 1
                                        border.color: "#18FFFFFF"
                                        implicitWidth: heroTitleIdLabel.implicitWidth + 16
                                        implicitHeight: 30
                                        visible: selectedHost && Boolean(selectedHost.titleId)

                                        Label {
                                            id: heroTitleIdLabel
                                            anchors.centerIn: parent
                                            text: (selectedHost && selectedHost.titleId) ? selectedHost.titleId : ""
                                            font.pixelSize: 12
                                            color: "#94A3B8"
                                        }
                                    }
                                }

                                // Action Buttons
                                Flow {
                                    Layout.fillWidth: true
                                    Layout.topMargin: 8
                                    spacing: 10

                                    // Primary Glowing CTA
                                    Item {
                                        height: 46
                                        width: playCtaRow.implicitWidth + 42

                                        Rectangle {
                                            anchors.fill: parent
                                            anchors.margins: -4
                                            radius: 18
                                            color: selectedIsStandby ? "#38F59E0B" : "#440EA5E9"
                                            opacity: playCtaMouse.containsMouse ? 1.0 : 0.6
                                            Behavior on opacity { NumberAnimation { duration: 150 } }
                                        }

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: 14
                                            scale: playCtaMouse.pressed ? 0.97 : 1.0
                                            Behavior on scale { NumberAnimation { duration: 90 } }

                                            gradient: Gradient {
                                                orientation: Gradient.Horizontal
                                                GradientStop {
                                                    position: 0.0
                                                    color: selectedIsStandby
                                                        ? (playCtaMouse.containsMouse ? "#FBBF24" : "#F59E0B")
                                                        : (playCtaMouse.containsMouse ? "#38BDF8" : "#0EA5E9")
                                                }
                                                GradientStop {
                                                    position: 1.0
                                                    color: selectedIsStandby
                                                        ? (playCtaMouse.containsMouse ? "#EA580C" : "#D97706")
                                                        : (playCtaMouse.containsMouse ? "#0284C7" : "#0066EE")
                                                }
                                            }
                                            border.width: 1
                                            border.color: "#88FFFFFF"

                                            Rectangle {
                                                anchors {
                                                    top: parent.top
                                                    left: parent.left
                                                    right: parent.right
                                                    topMargin: 1
                                                    leftMargin: 14
                                                    rightMargin: 14
                                                }
                                                height: 1
                                                color: "#66FFFFFF"
                                            }

                                            RowLayout {
                                                id: playCtaRow
                                                anchors.centerIn: parent
                                                spacing: 10

                                                Text {
                                                    text: selectedIsStandby ? "▲" : "▶"
                                                    font.pixelSize: 13
                                                    color: "#FFFFFF"
                                                }

                                                Label {
                                                    text: {
                                                        if (!selectedHost) return qsTr("Stream Now");
                                                        if (selectedIsStandby) return qsTr("Wake & Stream");
                                                        if (!selectedHost.registered && !selectedHost.duid) return qsTr("Register & Play");
                                                        return qsTr("Stream Now");
                                                    }
                                                    font.pixelSize: 15
                                                    font.bold: true
                                                    color: "#FFFFFF"
                                                }
                                            }

                                            MouseArea {
                                                id: playCtaMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: if (hostsView.currentItem) hostsView.currentItem.connectToHost()
                                            }
                                        }
                                    }

                                    Rectangle {
                                        visible: selectedHost && selectedHost.registered && !selectedHost.duid && !selectedHost.discovered
                                        height: 46
                                        width: wakeRow.implicitWidth + 26
                                        radius: 14
                                        color: wakeMouse.containsMouse ? "#240EA5E9" : "#10FFFFFF"
                                        border.width: 1
                                        border.color: wakeMouse.containsMouse ? "#6638BDF8" : "#1CFFFFFF"

                                        RowLayout {
                                            id: wakeRow
                                            anchors.centerIn: parent
                                            spacing: 8

                                            Image {
                                                width: 18
                                                height: 18
                                                sourceSize: Qt.size(18, 18)
                                                source: root.controllerButton("pyramid")
                                            }

                                            Label {
                                                text: qsTr("Wake Up")
                                                font.pixelSize: 14
                                                font.weight: Font.Medium
                                                color: "#7DD3FC"
                                            }
                                        }

                                        MouseArea {
                                            id: wakeMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: if (hostsView.currentItem) hostsView.currentItem.wakeUpHost()
                                        }
                                    }

                                    Rectangle {
                                        visible: selectedHost && selectedHost.registered
                                        height: 46
                                        width: pinRow.implicitWidth + 26
                                        radius: 14
                                        color: pinMouse.containsMouse ? "#1EFFFFFF" : "#0DFFFFFF"
                                        border.width: 1
                                        border.color: pinMouse.containsMouse ? "#36FFFFFF" : "#1AFFFFFF"

                                        RowLayout {
                                            id: pinRow
                                            anchors.centerIn: parent
                                            spacing: 8

                                            Image {
                                                width: 18
                                                height: 18
                                                sourceSize: Qt.size(18, 18)
                                                source: "qrc:/icons/l1.svg"
                                                opacity: 0.85
                                            }

                                            Label {
                                                text: qsTr("Console PIN")
                                                font.pixelSize: 14
                                                font.weight: Font.Medium
                                                color: "#E2E8F0"
                                            }
                                        }

                                        MouseArea {
                                            id: pinMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: if (hostsView.currentItem) hostsView.currentItem.setConsolePin()
                                        }
                                    }

                                    Rectangle {
                                        visible: hasVisibleHost
                                        height: 46
                                        width: delRow.implicitWidth + 26
                                        radius: 14
                                        color: delMouse.containsMouse ? "#30F43F5E" : "#14F43F5E"
                                        border.width: 1
                                        border.color: delMouse.containsMouse ? "#77FDA4AF" : "#30F43F5E"

                                        RowLayout {
                                            id: delRow
                                            anchors.centerIn: parent
                                            spacing: 8

                                            Image {
                                                width: 18
                                                height: 18
                                                sourceSize: Qt.size(18, 18)
                                                source: root.controllerButton("box")
                                            }

                                            Label {
                                                text: (selectedHost && selectedHost.discovered && !selectedHost.registered) ? qsTr("Hide") : qsTr("Remove")
                                                font.pixelSize: 14
                                                font.weight: Font.Medium
                                                color: "#FDA4AF"
                                            }
                                        }

                                        MouseArea {
                                            id: delMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: if (hostsView.currentItem) hostsView.currentItem.deleteHost()
                                        }
                                    }
                                }
                            }
                        }

                        // EMPTY STATE
                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 14
                            visible: !hasVisibleHost

                            Item {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: 88
                                Layout.preferredHeight: 88

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 84
                                    height: 84
                                    radius: 42
                                    color: "transparent"
                                    border.width: 1
                                    border.color: "#3838BDF8"

                                    SequentialAnimation on scale {
                                        loops: Animation.Infinite
                                        running: consolePane.visible && !hasVisibleHost && Chiaki.discoveryEnabled
                                        NumberAnimation { from: 0.7; to: 1.25; duration: 1500; easing.type: Easing.OutCubic }
                                    }
                                    SequentialAnimation on opacity {
                                        loops: Animation.Infinite
                                        running: consolePane.visible && !hasVisibleHost && Chiaki.discoveryEnabled
                                        NumberAnimation { from: 0.7; to: 0.0; duration: 1500; easing.type: Easing.OutCubic }
                                    }
                                }

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 52
                                    height: 52
                                    radius: 26
                                    color: "#1A0EA5E9"
                                    border.width: 1
                                    border.color: "#5538BDF8"

                                    Image {
                                        anchors.centerIn: parent
                                        width: 26
                                        height: 26
                                        sourceSize: Qt.size(26, 26)
                                        source: "qrc:/icons/discover-" + (Chiaki.discoveryEnabled ? "" : "off-") + "24px.svg"
                                    }
                                }
                            }

                            Label {
                                Layout.alignment: Qt.AlignHCenter
                                text: Chiaki.discoveryEnabled ? qsTr("Scanning for PlayStation Consoles...") : qsTr("No Consoles Detected")
                                font.pixelSize: 22
                                font.bold: true
                                color: "#F8FAFC"
                            }

                            Label {
                                Layout.alignment: Qt.AlignHCenter
                                text: qsTr("Make sure your PS5 or PS4 is awake or in Rest Mode on your local network.")
                                font.pixelSize: 14
                                color: "#7C8BA6"
                            }

                            RowLayout {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.topMargin: 8
                                spacing: 12

                                Rectangle {
                                    radius: 12
                                    implicitHeight: 42
                                    implicitWidth: addEmptyLbl.implicitWidth + 34
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: "#0EA5E9" }
                                        GradientStop { position: 1.0; color: "#0070F3" }
                                    }
                                    border.width: 1
                                    border.color: "#77FFFFFF"

                                    Label {
                                        id: addEmptyLbl
                                        anchors.centerIn: parent
                                        text: qsTr("+  Add PlayStation")
                                        font.pixelSize: 14
                                        font.bold: true
                                        color: "#FFFFFF"
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.showAddConsoleDialog()
                                    }
                                }
                            }
                        }
                    }

                    // RIGHT 36%: LIVE PIPELINE TELEMETRY + INSTANT UPSCALER BENTO PANEL
                    ColumnLayout {
                        Layout.preferredWidth: 400
                        Layout.minimumWidth: 360
                        Layout.maximumWidth: 460
                        Layout.fillHeight: true
                        spacing: 14

                        // Card 1: Active Pipeline Telemetry Grid
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 22
                            color: "#DC0A0F1C"
                            border.width: 1
                            border.color: "#1CFFFFFF"

                            Rectangle {
                                anchors {
                                    top: parent.top
                                    left: parent.left
                                    right: parent.right
                                    topMargin: 1
                                    leftMargin: 24
                                    rightMargin: 24
                                }
                                height: 1
                                color: "#28FFFFFF"
                            }

                            ColumnLayout {
                                anchors {
                                    fill: parent
                                    margins: 18
                                }
                                spacing: 12

                                RowLayout {
                                    Layout.fillWidth: true

                                    Label {
                                        text: qsTr("ACTIVE PIPELINE")
                                        font.pixelSize: 11
                                        font.bold: true
                                        font.letterSpacing: 1.6
                                        color: "#38BDF8"
                                    }

                                    Item { Layout.fillWidth: true }

                                    Label {
                                        text: qsTr("Configure →")
                                        font.pixelSize: 12
                                        font.weight: Font.Medium
                                        color: cfgLinkMouse.containsMouse ? "#7DD3FC" : "#64748B"

                                        MouseArea {
                                            id: cfgLinkMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.showSettingsDialog()
                                        }
                                    }
                                }

                                GridLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    columns: 2
                                    rowSpacing: 10
                                    columnSpacing: 10

                                    component MetricTile: Rectangle {
                                        property string eyebrow: ""
                                        property string value: ""
                                        property color accentColor: "#F8FAFC"
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: 13
                                        color: "#09FFFFFF"
                                        border.width: 1
                                        border.color: "#12FFFFFF"

                                        ColumnLayout {
                                            anchors {
                                                fill: parent
                                                leftMargin: 12
                                                rightMargin: 10
                                                topMargin: 8
                                                bottomMargin: 8
                                            }
                                            spacing: 3

                                            Label {
                                                text: eyebrow
                                                font.pixelSize: 10
                                                font.bold: true
                                                font.letterSpacing: 1.1
                                                color: "#64748B"
                                            }

                                            Label {
                                                Layout.fillWidth: true
                                                text: value
                                                font.pixelSize: 13
                                                font.bold: true
                                                color: accentColor
                                                elide: Text.ElideRight
                                            }
                                        }
                                    }

                                    MetricTile {
                                        eyebrow: qsTr("STREAM")
                                        value: consolePane.activeResolutionLabel
                                    }

                                    MetricTile {
                                        eyebrow: qsTr("BANDWIDTH")
                                        value: consolePane.activeBitrateCodecLabel
                                    }

                                    MetricTile {
                                        eyebrow: qsTr("UPSCALER")
                                        value: consolePane.activeUpscalerLabel
                                        accentColor: "#7DD3FC"
                                    }

                                    MetricTile {
                                        eyebrow: qsTr("RENDERER")
                                        value: consolePane.activeRendererLabel
                                        accentColor: "#6EE7B7"
                                    }
                                }
                            }
                        }

                        // Card 2: Instant Quick Controls (1-Click Upscaler, Target & Quality Shaders)
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 204
                            radius: 22
                            color: "#DC0A0F1C"
                            border.width: 1
                            border.color: "#1CFFFFFF"

                            Rectangle {
                                anchors {
                                    top: parent.top
                                    left: parent.left
                                    right: parent.right
                                    topMargin: 1
                                    leftMargin: 24
                                    rightMargin: 24
                                }
                                height: 1
                                color: "#28FFFFFF"
                            }

                            ColumnLayout {
                                anchors {
                                    fill: parent
                                    margins: 16
                                }
                                spacing: 8

                                RowLayout {
                                    Layout.fillWidth: true

                                    Label {
                                        text: qsTr("QUICK ENHANCEMENT")
                                        font.pixelSize: 11
                                        font.bold: true
                                        font.letterSpacing: 1.6
                                        color: "#94A3B8"
                                    }

                                    Item { Layout.fillWidth: true }

                                    // Quick VSync Toggle Chip
                                    Rectangle {
                                        radius: 9
                                        implicitHeight: 24
                                        implicitWidth: vsyncQuickLbl.implicitWidth + 18
                                        color: Chiaki.settings.vSyncEnabled ? "#2010B981" : "#0DFFFFFF"
                                        border.width: 1
                                        border.color: Chiaki.settings.vSyncEnabled ? "#5510B981" : "#18FFFFFF"

                                        Label {
                                            id: vsyncQuickLbl
                                            anchors.centerIn: parent
                                            text: Chiaki.settings.vSyncEnabled ? qsTr("VSync: ON") : qsTr("VSync: OFF")
                                            font.pixelSize: 11
                                            font.bold: true
                                            color: Chiaki.settings.vSyncEnabled ? "#6EE7B7" : "#94A3B8"
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                Chiaki.settings.autoOptimizeEnabled = false;
                                                Chiaki.settings.vSyncEnabled = !Chiaki.settings.vSyncEnabled;
                                                if (Chiaki.window.runtimeRendererBackend === 1 && Chiaki.settings.restartApplication())
                                                    Qt.quit();
                                            }
                                        }
                                    }
                                }

                                // Upscaler Dropdown (all upscalers)
                                C.ComboBox {
                                    id: quickUpscalerCombo
                                    Layout.fillWidth: true
                                    implicitHeight: 36
                                    font.pixelSize: 13
                                    model: consolePane.quickUpscalerLabels
                                    currentIndex: consolePane.quickUpscalerCurrentIndex
                                    onActivated: (index) => {
                                        consolePane.applyQuickUpscalerOption(index);
                                        consolePane.forceActiveFocus();
                                    }
                                }

                                // 1-Click Target Resolution Pills
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    SegPill {
                                        text: "Auto"
                                        active: Chiaki.settings.upscaleTarget === 0
                                        onClicked: {
                                            Chiaki.settings.autoOptimizeEnabled = false;
                                            Chiaki.settings.upscaleTarget = 0;
                                        }
                                    }
                                    SegPill {
                                        text: "1080p"
                                        active: Chiaki.settings.upscaleTarget === 1
                                        onClicked: {
                                            Chiaki.settings.autoOptimizeEnabled = false;
                                            Chiaki.settings.upscaleTarget = 1;
                                        }
                                    }
                                    SegPill {
                                        text: "2K QHD"
                                        active: Chiaki.settings.upscaleTarget === 2
                                        onClicked: {
                                            Chiaki.settings.autoOptimizeEnabled = false;
                                            Chiaki.settings.upscaleTarget = 2;
                                        }
                                    }
                                    SegPill {
                                        text: "4K UHD"
                                        active: Chiaki.settings.upscaleTarget === 3
                                        onClicked: {
                                            Chiaki.settings.autoOptimizeEnabled = false;
                                            Chiaki.settings.upscaleTarget = 3;
                                        }
                                    }
                                }

                                // 1-Click Quality Shader Pills (CfL, SSim, CAS)
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    SegPill {
                                        text: Chiaki.settings.chromaReconstructionEnabled ? qsTr("CfL: ON") : qsTr("CfL: OFF")
                                        active: Chiaki.settings.chromaReconstructionEnabled
                                        onClicked: {
                                            Chiaki.settings.autoOptimizeEnabled = false;
                                            Chiaki.settings.chromaReconstructionEnabled = !Chiaki.settings.chromaReconstructionEnabled;
                                        }
                                    }
                                    SegPill {
                                        text: Chiaki.settings.ssimDownscalerEnabled ? qsTr("SSim: ON") : qsTr("SSim: OFF")
                                        active: Chiaki.settings.ssimDownscalerEnabled
                                        onClicked: {
                                            Chiaki.settings.autoOptimizeEnabled = false;
                                            Chiaki.settings.ssimDownscalerEnabled = !Chiaki.settings.ssimDownscalerEnabled;
                                        }
                                    }
                                    SegPill {
                                        text: Chiaki.settings.casSharpness > 0
                                            ? qsTr("CAS: %1%").arg(Chiaki.settings.casSharpness)
                                            : qsTr("CAS: OFF")
                                        active: Chiaki.settings.casSharpness > 0
                                        onClicked: {
                                            Chiaki.settings.autoOptimizeEnabled = false;
                                            const cur = Chiaki.settings.casSharpness;
                                            Chiaki.settings.casSharpness = cur < 30 ? 30 : (cur < 60 ? 60 : (cur < 100 ? 100 : 0));
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // --------------------------------------------------------
                // CONSOLE DOCK CAROUSEL
                // --------------------------------------------------------
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.minimumHeight: 24
                        spacing: 10

                        Label {
                            text: qsTr("CONSOLE DOCK")
                            font.pixelSize: 12
                            font.bold: true
                            font.letterSpacing: 1.6
                            color: "#8597B2"
                        }

                        Rectangle {
                            radius: 9
                            color: "#1638BDF8"
                            border.width: 1
                            border.color: "#3838BDF8"
                            implicitWidth: dockCountLabel.implicitWidth + 16
                            implicitHeight: 20

                            Label {
                                id: dockCountLabel
                                anchors.centerIn: parent
                                text: consolePane.visibleHostCount
                                font.pixelSize: 11
                                font.bold: true
                                color: "#7DD3FC"
                            }
                        }

                        Rectangle {
                            radius: 10
                            implicitHeight: 24
                            implicitWidth: dockAddLbl.implicitWidth + 20
                            color: dockAddMouse.containsMouse ? "#280EA5E9" : "#160EA5E9"
                            border.width: 1
                            border.color: dockAddMouse.containsMouse ? "#8838BDF8" : "#4438BDF8"

                            Label {
                                id: dockAddLbl
                                anchors.centerIn: parent
                                text: qsTr("+ Add PlayStation")
                                font.pixelSize: 11
                                font.bold: true
                                color: "#7DD3FC"
                            }

                            MouseArea {
                                id: dockAddMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.showAddConsoleDialog()
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Label {
                            text: Chiaki.discoveryEnabled ? qsTr("●  Auto-discovery active") : qsTr("○  Discovery paused")
                            font.pixelSize: 12
                            color: Chiaki.discoveryEnabled ? "#34D399" : "#64748B"
                        }
                    }

                    ListView {
                        id: hostsView
                        Layout.fillWidth: true
                        Layout.preferredHeight: 96
                        orientation: ListView.Horizontal
                        spacing: 14
                        clip: true
                        keyNavigationWraps: true
                        model: Chiaki.hosts

                        onCountChanged: {
                            if (hostsView.count === 0)
                                return;
                            if (hostsView.currentIndex < 0 || !hostsView.currentItem || !hostsView.currentItem.visible)
                                consolePane.selectFirstVisibleHost();
                        }

                        delegate: Item {
                            id: delegate
                            readonly property var hostData: modelData
                            readonly property bool isCurrent: ListView.isCurrentItem
                            visible: modelData.display
                            width: modelData.display ? 276 : 0
                            height: 92

                            function connectToHost() {
                                if(modelData.discovered)
                                    Chiaki.connectToHost(index, modelData.name);
                                else
                                    Chiaki.connectToHost(index);
                            }

                            function wakeUpHost() {
                                if(!modelData.discovered && !modelData.duid)
                                    Chiaki.wakeUpHost(index);
                            }

                            function deleteHost() {
                                removeConsoleDialog.openFor(index, modelData);
                            }

                            function setConsolePin() {
                                root.showConsolePinDialog(index);
                            }

                            Rectangle {
                                id: tileSurface
                                anchors.fill: parent
                                anchors.margins: 2
                                radius: 16
                                scale: tileMouse.pressed ? 0.98 : 1.0
                                Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

                                color: delegate.isCurrent ? "#EE11182B" : (tileMouse.containsMouse ? "#CC101728" : "#B30A0E19")
                                border.width: delegate.isCurrent ? 1.5 : 1
                                border.color: delegate.isCurrent ? "#38BDF8" : (tileMouse.containsMouse ? "#2EFFFFFF" : "#14FFFFFF")

                                Behavior on border.color { ColorAnimation { duration: 150 } }

                                Rectangle {
                                    height: 3
                                    radius: 2
                                    anchors {
                                        left: parent.left
                                        right: parent.right
                                        bottom: parent.bottom
                                        leftMargin: 30
                                        rightMargin: 30
                                        bottomMargin: 2
                                    }
                                    visible: delegate.isCurrent
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: "transparent" }
                                        GradientStop { position: 0.5; color: "#38BDF8" }
                                        GradientStop { position: 1.0; color: "transparent" }
                                    }
                                }

                                RowLayout {
                                    anchors {
                                        fill: parent
                                        leftMargin: 16
                                        rightMargin: 16
                                        topMargin: 12
                                        bottomMargin: 14
                                    }
                                    spacing: 14

                                    Rectangle {
                                        Layout.preferredWidth: 54
                                        Layout.preferredHeight: 54
                                        radius: 13
                                        color: "#070B14"
                                        border.width: 1
                                        border.color: delegate.isCurrent ? "#3838BDF8" : "#16FFFFFF"

                                        Image {
                                            anchors.centerIn: parent
                                            width: 40
                                            height: 36
                                            fillMode: Image.PreserveAspectFit
                                            source: "image://svg/console-ps" + (modelData.ps5 ? "5" : "4") + (modelData.state == "standby" ? "#light_standby" : "#light_on")
                                            sourceSize: Qt.size(40, 36)
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.alignment: Qt.AlignVCenter
                                        spacing: 4

                                        RowLayout {
                                            spacing: 8

                                            Label {
                                                Layout.fillWidth: true
                                                text: modelData.name ? modelData.name : (modelData.ps5 ? "PS5" : "PS4")
                                                font.pixelSize: 15
                                                font.bold: true
                                                color: delegate.isCurrent ? "#F8FAFC" : "#CBD5E1"
                                                elide: Text.ElideRight
                                            }

                                            Rectangle {
                                                readonly property bool isStandby: modelData.state == "standby"
                                                readonly property bool isPsn: Boolean(modelData.duid) && !modelData.discovered
                                                width: 8
                                                height: 8
                                                radius: 4
                                                color: isPsn ? "#38BDF8" : (isStandby ? "#F59E0B" : "#10B981")
                                            }
                                        }

                                        Label {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            font.pixelSize: 12
                                            color: "#64748B"
                                            text: {
                                                if (modelData.address)
                                                    return Chiaki.settings.streamerMode ? "hidden" : modelData.address;
                                                return modelData.duid ? qsTr("PSN Remote") : qsTr("Manual Host");
                                            }
                                        }

                                        Label {
                                            font.pixelSize: 11
                                            font.weight: Font.Medium
                                            color: delegate.isCurrent ? "#7DD3FC" : "#475569"
                                            text: delegate.isCurrent ? qsTr("Selected  ·  Click again to stream") : (modelData.state ? modelData.state : qsTr("ready"))
                                        }
                                    }
                                }

                                MouseArea {
                                    id: tileMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (hostsView.currentIndex === index)
                                            delegate.connectToHost();
                                        else
                                            hostsView.currentIndex = index;
                                    }
                                    onDoubleClicked: delegate.connectToHost()
                                }
                            }
                        }
                    }
                }

                // --------------------------------------------------------
                // FOOTER CONTROL LEGEND & VERSION PILL
                // --------------------------------------------------------
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 16

                    component HintChip: RowLayout {
                        property string keyLabel: ""
                        property string actionLabel: ""
                        spacing: 6

                        Rectangle {
                            radius: 6
                            color: "#12FFFFFF"
                            border.width: 1
                            border.color: "#1EFFFFFF"
                            implicitWidth: kLbl.implicitWidth + 12
                            implicitHeight: 22

                            Label {
                                id: kLbl
                                anchors.centerIn: parent
                                text: keyLabel
                                font.pixelSize: 11
                                font.bold: true
                                color: "#CBD5E1"
                            }
                        }

                        Label {
                            text: actionLabel
                            font.pixelSize: 12
                            color: "#64748B"
                        }
                    }

                    HintChip { keyLabel: "Enter"; actionLabel: qsTr("Stream") }
                    HintChip { keyLabel: "← →"; actionLabel: qsTr("Switch Console") }
                    HintChip { keyLabel: "F2"; actionLabel: qsTr("Add PlayStation") }
                    HintChip { keyLabel: "Del"; actionLabel: qsTr("Remove"); visible: consolePane.hasVisibleHost }
                    HintChip { keyLabel: "Esc"; actionLabel: qsTr("Quit") }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        radius: 8
                        color: "#0CFFFFFF"
                        border.width: 1
                        border.color: "#14FFFFFF"
                        implicitWidth: versionLabel.implicitWidth + 18
                        implicitHeight: 24

                        Label {
                            id: versionLabel
                            anchors.centerIn: parent
                            text: "Chiaki-pd  v" + Qt.application.version
                            font.pixelSize: 11
                            color: "#64748B"
                        }
                    }
                }
            }
        }
    }

    Dialog {
        id: donateDialog
        parent: Overlay.overlay
        x: Math.round((root.width - width) / 2)
        y: Math.round((root.height - height) / 2)
        modal: true
        padding: 30
        topPadding: 28
        bottomPadding: 28
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        onOpened: donateCloseBtn.forceActiveFocus(Qt.TabFocusReason)
        onClosed: consolePane.forceActiveFocus(Qt.TabFocusReason)

        background: Rectangle {
            radius: 24
            color: "#F5090D18"
            border.width: 1
            border.color: "#2CFFFFFF"

            Rectangle {
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    topMargin: 1
                    leftMargin: 30
                    rightMargin: 30
                }
                height: 1
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.5; color: "#55FFFFFF" }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }
        }

        ColumnLayout {
            spacing: 16
            Keys.onEscapePressed: donateDialog.close()

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                radius: 10
                color: "#1F0EA5E9"
                border.width: 1
                border.color: "#5538BDF8"
                implicitWidth: paypalBadgeLbl.implicitWidth + 20
                implicitHeight: 24

                Label {
                    id: paypalBadgeLbl
                    anchors.centerIn: parent
                    text: qsTr("PAYPAL DONATION")
                    font.pixelSize: 10
                    font.bold: true
                    font.letterSpacing: 1.4
                    color: "#7DD3FC"
                }
            }

            Label {
                Layout.alignment: Qt.AlignHCenter
                text: qsTr("Support Development")
                font.pixelSize: 22
                font.bold: true
                color: "#F8FAFC"
            }

            Label {
                Layout.alignment: Qt.AlignHCenter
                Layout.maximumWidth: 320
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                font.pixelSize: 13
                color: "#94A3B8"
                text: qsTr("Scan this QR code with your phone camera or the PayPal app to send a donation.")
            }

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 4
                Layout.preferredWidth: 236
                Layout.preferredHeight: 236
                radius: 20
                color: "#FFFFFF"
                border.width: 2
                border.color: "#4438BDF8"

                Image {
                    anchors.centerIn: parent
                    width: 212
                    height: 212
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    sourceSize: Qt.size(212, 212)
                    source: "qrc:/icons/paypal_donate_qr.png"
                }
            }

            C.Button {
                id: donateCloseBtn
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 6
                Layout.preferredWidth: 148
                Layout.preferredHeight: 42
                primary: true
                text: qsTr("Close")
                onClicked: donateDialog.close()
            }
        }
    }

    Dialog {
        id: removeConsoleDialog
        property int targetIndex: -1
        property var targetHost: null

        function openFor(idx, hostObj) {
            if (!hostObj)
                return;
            targetIndex = idx;
            targetHost = hostObj;
            open();
        }

        function performRemove(removeRegistration, hideDiscovered) {
            const idx = targetIndex;
            close();
            if (idx >= 0) {
                Chiaki.removeHost(idx, removeRegistration, hideDiscovered);
                Qt.callLater(consolePane.selectFirstVisibleHost);
            }
        }

        readonly property bool isDiscovered: Boolean(targetHost && targetHost.discovered)
        readonly property bool isRegistered: Boolean(targetHost && targetHost.registered)
        readonly property string hostTitle: targetHost ? (targetHost.name ? targetHost.name : (targetHost.ps5 ? "PlayStation 5" : "PlayStation 4")) : ""
        readonly property string hostModeText: {
            if (!targetHost) return "";
            const gen = targetHost.ps5 ? "PlayStation 5" : "PlayStation 4";
            const mode = targetHost.duid && !targetHost.discovered ? "PSN Cloud" : (targetHost.discovered ? "LAN Direct" : "Manual Host");
            return gen + "  •  " + mode;
        }

        parent: Overlay.overlay
        x: Math.round((root.width - width) / 2)
        y: Math.round((root.height - height) / 2)
        width: Math.min(480, root.width - 80)
        modal: true
        padding: 26
        topPadding: 24
        bottomPadding: 24
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        onOpened: removeCancelBtn.forceActiveFocus(Qt.TabFocusReason)
        onClosed: consolePane.forceActiveFocus(Qt.TabFocusReason)

        background: Rectangle {
            radius: 24
            color: "#F5090D18"
            border.width: 1
            border.color: "#2CFFFFFF"

            Rectangle {
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    topMargin: 1
                    leftMargin: 30
                    rightMargin: 30
                }
                height: 1
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.5; color: "#55F43F5E" }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }
        }

        ColumnLayout {
            width: parent.width
            spacing: 14
            Keys.onEscapePressed: removeConsoleDialog.close()

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                radius: 10
                color: "#22F43F5E"
                border.width: 1
                border.color: "#55F43F5E"
                implicitWidth: removeBadgeLbl.implicitWidth + 20
                implicitHeight: 24

                Label {
                    id: removeBadgeLbl
                    anchors.centerIn: parent
                    text: (removeConsoleDialog.isDiscovered && !removeConsoleDialog.isRegistered) ? qsTr("HIDE PLAYSTATION") : qsTr("REMOVE PLAYSTATION")
                    font.pixelSize: 10
                    font.bold: true
                    font.letterSpacing: 1.2
                    color: "#FDA4AF"
                }
            }

            Label {
                Layout.alignment: Qt.AlignHCenter
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: removeConsoleDialog.hostTitle
                font.pixelSize: 21
                font.bold: true
                color: "#F8FAFC"
                elide: Text.ElideRight
            }

            Label {
                Layout.alignment: Qt.AlignHCenter
                text: removeConsoleDialog.hostModeText
                font.pixelSize: 12
                color: "#7C8BA6"
            }

            Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                font.pixelSize: 13
                color: "#CBD5E1"
                text: {
                    if (removeConsoleDialog.isDiscovered && removeConsoleDialog.isRegistered)
                        return qsTr("Remove this console's pairing credentials and hide it from the PlayStation Hub, or unregister it while keeping it visible on LAN.");
                    if (removeConsoleDialog.isDiscovered && !removeConsoleDialog.isRegistered)
                        return qsTr("Hide this discovered console from the PlayStation Hub. You can always bring it back from Add PlayStation or Settings → Consoles.");
                    return qsTr("Remove this PlayStation and its saved credentials from the PlayStation Hub?");
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.topMargin: 6
                spacing: 10

                C.Button {
                    visible: removeConsoleDialog.isDiscovered && removeConsoleDialog.isRegistered
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    danger: true
                    text: qsTr("Remove & Hide")
                    onClicked: removeConsoleDialog.performRemove(true, true)
                }

                C.Button {
                    visible: removeConsoleDialog.isDiscovered && removeConsoleDialog.isRegistered
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    text: qsTr("Unregister Only (Keep Visible on LAN)")
                    onClicked: removeConsoleDialog.performRemove(true, false)
                }

                C.Button {
                    visible: removeConsoleDialog.isDiscovered && !removeConsoleDialog.isRegistered
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    danger: true
                    text: qsTr("Hide from Hub")
                    onClicked: removeConsoleDialog.performRemove(false, true)
                }

                C.Button {
                    visible: !removeConsoleDialog.isDiscovered
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    danger: true
                    text: qsTr("Remove PlayStation")
                    onClicked: removeConsoleDialog.performRemove(true, false)
                }

                C.Button {
                    id: removeCancelBtn
                    Layout.fillWidth: true
                    Layout.preferredHeight: 40
                    text: qsTr("Cancel")
                    onClicked: removeConsoleDialog.close()
                }
            }
        }
    }

    Popup {
        id: profileSwitcherPopup
        property bool addingProfile: false
        property bool hasPendingDelete: false
        property string pendingDeleteProfile: ""
        property bool hasEditingProfile: false
        property string editingProfileKey: ""
        property string validationError: ""
        property string editValidationError: ""

        function openBelowTrigger() {
            const p = profileHeaderTrigger.mapToItem(Overlay.overlay, 0, profileHeaderTrigger.height);
            x = Math.max(16, Math.min(p.x, root.width - width - 16));
            y = Math.max(16, Math.min(p.y + 8, root.height - implicitHeight - 16));
            open();
        }

        function clearTransientStates() {
            addingProfile = false;
            hasPendingDelete = false;
            pendingDeleteProfile = "";
            hasEditingProfile = false;
            editingProfileKey = "";
            validationError = "";
            editValidationError = "";
            newProfileField.text = "";
        }

        function switchToProfile(profileKey) {
            if (profileKey === consolePane.activeProfileName) {
                close();
                return;
            }
            Chiaki.settings.currentProfile = profileKey;
            close();
            Qt.callLater(consolePane.selectFirstVisibleHost);
        }

        function submitNewProfile() {
            const err = consolePane.validateProfileName(newProfileField.text, false, "");
            if (err.length > 0) {
                validationError = err;
                newProfileField.forceActiveFocus();
                return;
            }
            const cleanName = newProfileField.text.trim();
            validationError = "";
            Chiaki.settings.currentProfile = cleanName;
            addingProfile = false;
            newProfileField.text = "";
            close();
            Qt.callLater(consolePane.selectFirstVisibleHost);
        }

        function submitRenameProfile(profileKey, rawText) {
            const err = consolePane.validateProfileName(rawText, true, profileKey);
            if (err.length > 0) {
                editValidationError = err;
                return false;
            }
            const ok = Chiaki.settings.renameProfile(profileKey, rawText.trim());
            if (!ok) {
                editValidationError = qsTr("Could not rename profile.");
                return false;
            }
            editValidationError = "";
            hasEditingProfile = false;
            editingProfileKey = "";
            return true;
        }

        parent: Overlay.overlay
        width: 368
        modal: true
        focus: true
        padding: 18
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        Overlay.modal: Rectangle {
            color: "#5502050B"
        }

        onOpened: clearTransientStates()
        onClosed: consolePane.forceActiveFocus(Qt.TabFocusReason)

        background: Rectangle {
            radius: 20
            color: "#F5090D18"
            border.width: 1
            border.color: "#2CFFFFFF"

            Rectangle {
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    topMargin: 1
                    leftMargin: 24
                    rightMargin: 24
                }
                height: 1
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.5; color: "#5538BDF8" }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }
        }

        contentItem: ColumnLayout {
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Label {
                    Layout.fillWidth: true
                    text: qsTr("Each user keeps its own PSN account & paired consoles.")
                    font.pixelSize: 12
                    color: "#94A3B8"
                    wrapMode: Text.WordWrap
                }

                Label {
                    Layout.alignment: Qt.AlignTop
                    text: consolePane.userProfiles.length === 1
                        ? qsTr("1 user")
                        : qsTr("%1 users").arg(consolePane.userProfiles.length)
                    font.pixelSize: 11
                    color: "#64748B"
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: "#14FFFFFF"
            }

            Flickable {
                id: profileListFlick
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(profileListCol.implicitHeight, 290)
                clip: true
                contentWidth: width
                contentHeight: profileListCol.implicitHeight
                flickableDirection: Flickable.VerticalFlick
                boundsBehavior: Flickable.StopAtBounds

                ScrollBar.vertical: ScrollBar {
                    policy: profileListCol.implicitHeight > 290 ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
                }

                ColumnLayout {
                    id: profileListCol
                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: consolePane.userProfiles

                        delegate: Rectangle {
                            id: profileRow
                            required property var modelData
                            readonly property bool isCurrent: modelData.key === consolePane.activeProfileName
                            readonly property bool confirmingDelete: profileSwitcherPopup.hasPendingDelete && !modelData.isDefault && profileSwitcherPopup.pendingDeleteProfile === modelData.key
                            readonly property bool isEditing: profileSwitcherPopup.hasEditingProfile && profileSwitcherPopup.editingProfileKey === modelData.key

                            Layout.fillWidth: true
                            Layout.preferredHeight: {
                                if (isEditing) return profileSwitcherPopup.editValidationError.length > 0 ? 78 : 56;
                                if (confirmingDelete) return 56;
                                return 48;
                            }
                            radius: 12
                            color: {
                                if (confirmingDelete) return "#1DF43F5E";
                                if (isEditing) return "#1E0EA5E9";
                                if (isCurrent) return "#1A0EA5E9";
                                if (rowMouse.containsMouse) return "#14FFFFFF";
                                return "#08FFFFFF";
                            }
                            border.width: 1
                            border.color: {
                                if (confirmingDelete) return "#55F43F5E";
                                if (isEditing) return "#7738BDF8";
                                if (isCurrent) return "#5538BDF8";
                                if (rowMouse.containsMouse) return "#28FFFFFF";
                                return "#12FFFFFF";
                            }

                            onIsEditingChanged: {
                                if (isEditing) {
                                    editProfileField.text = modelData.label;
                                    Qt.callLater(() => {
                                        editProfileField.forceActiveFocus();
                                        editProfileField.selectAll();
                                    });
                                }
                            }

                            // Normal switch row
                            MouseArea {
                                id: rowMouse
                                anchors.fill: parent
                                visible: !profileRow.confirmingDelete && !profileRow.isEditing
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: profileSwitcherPopup.switchToProfile(profileRow.modelData.key)
                            }

                            RowLayout {
                                anchors {
                                    fill: parent
                                    leftMargin: 10
                                    rightMargin: 10
                                }
                                spacing: 8
                                visible: !profileRow.confirmingDelete && !profileRow.isEditing

                                Rectangle {
                                    Layout.preferredWidth: 30
                                    Layout.preferredHeight: 30
                                    radius: 15
                                    color: consolePane.profileAvatarColor(profileRow.modelData.key)
                                    border.width: 1
                                    border.color: profileRow.isCurrent ? "#AAFFFFFF" : "#33FFFFFF"

                                    Label {
                                        anchors.centerIn: parent
                                        text: consolePane.profileInitial(profileRow.modelData.label)
                                        font.pixelSize: 13
                                        font.bold: true
                                        color: "#FFFFFF"
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1

                                    Label {
                                        Layout.fillWidth: true
                                        text: profileRow.modelData.label
                                        font.pixelSize: 13
                                        font.weight: profileRow.isCurrent ? Font.DemiBold : Font.Medium
                                        color: "#F8FAFC"
                                        elide: Text.ElideRight
                                    }

                                    Label {
                                        text: profileRow.isCurrent
                                            ? qsTr("Active")
                                            : (profileRow.modelData.isDefault ? qsTr("Default user") : qsTr("Click to switch"))
                                        font.pixelSize: 11
                                        color: profileRow.isCurrent ? "#7DD3FC" : "#64748B"
                                    }
                                }

                                Label {
                                    visible: profileRow.isCurrent
                                    text: "✓"
                                    font.pixelSize: 14
                                    font.bold: true
                                    color: "#38BDF8"
                                }

                                // Edit / Rename button
                                Rectangle {
                                    Layout.preferredWidth: 26
                                    Layout.preferredHeight: 26
                                    radius: 8
                                    color: editBtnMouse.containsMouse ? "#280EA5E9" : "#12FFFFFF"
                                    border.width: 1
                                    border.color: editBtnMouse.containsMouse ? "#7738BDF8" : "#18FFFFFF"

                                    Image {
                                        anchors.centerIn: parent
                                        width: 13
                                        height: 13
                                        sourceSize: Qt.size(13, 13)
                                        smooth: true
                                        opacity: editBtnMouse.containsMouse ? 1.0 : 0.78
                                        source: "data:image/svg+xml;utf8," + encodeURIComponent(
                                            "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='" +
                                            (editBtnMouse.containsMouse ? "#7DD3FC" : "#CBD5E1") +
                                            "' stroke-width='2.1' stroke-linecap='round' stroke-linejoin='round'>" +
                                            "<path d='M12 20h9'/>" +
                                            "<path d='M16.5 3.5a2.12 2.12 0 1 1 3 3L7 19l-4 1 1-4Z'/></svg>")
                                    }

                                    MouseArea {
                                        id: editBtnMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            profileSwitcherPopup.hasPendingDelete = false;
                                            profileSwitcherPopup.pendingDeleteProfile = "";
                                            profileSwitcherPopup.addingProfile = false;
                                            profileSwitcherPopup.editValidationError = "";
                                            profileSwitcherPopup.editingProfileKey = profileRow.modelData.key;
                                            profileSwitcherPopup.hasEditingProfile = true;
                                        }
                                    }
                                }

                                // Remove button (non-default profiles only)
                                Rectangle {
                                    visible: !profileRow.modelData.isDefault
                                    Layout.preferredWidth: 26
                                    Layout.preferredHeight: 26
                                    radius: 8
                                    color: delBtnMouse.containsMouse ? "#38F43F5E" : "#12FFFFFF"
                                    border.width: 1
                                    border.color: delBtnMouse.containsMouse ? "#88FDA4AF" : "#18FFFFFF"

                                    Label {
                                        anchors.centerIn: parent
                                        text: "×"
                                        font.pixelSize: 15
                                        font.weight: Font.Medium
                                        color: delBtnMouse.containsMouse ? "#FDA4AF" : "#94A3B8"
                                    }

                                    MouseArea {
                                        id: delBtnMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            profileSwitcherPopup.hasEditingProfile = false;
                                            profileSwitcherPopup.editingProfileKey = "";
                                            profileSwitcherPopup.editValidationError = "";
                                            profileSwitcherPopup.addingProfile = false;
                                            profileSwitcherPopup.pendingDeleteProfile = profileRow.modelData.key;
                                            profileSwitcherPopup.hasPendingDelete = true;
                                        }
                                    }
                                }
                            }

                            // Inline edit / rename state
                            ColumnLayout {
                                anchors {
                                    fill: parent
                                    leftMargin: 10
                                    rightMargin: 10
                                    topMargin: 8
                                    bottomMargin: 8
                                }
                                spacing: 5
                                visible: profileRow.isEditing

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    TextField {
                                        id: editProfileField
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 34
                                        font.pixelSize: 13
                                        color: "#F8FAFC"
                                        placeholderText: profileRow.modelData.isDefault ? qsTr("Default") : qsTr("Profile name")
                                        placeholderTextColor: "#64748B"
                                        selectionColor: "#4438BDF8"
                                        selectedTextColor: "#FFFFFF"
                                        leftPadding: 10
                                        rightPadding: 10
                                        maximumLength: 32
                                        onTextChanged: {
                                            if (profileSwitcherPopup.editValidationError.length > 0)
                                                profileSwitcherPopup.editValidationError = "";
                                        }
                                        onAccepted: profileSwitcherPopup.submitRenameProfile(profileRow.modelData.key, editProfileField.text)
                                        Keys.onEscapePressed: {
                                            profileSwitcherPopup.hasEditingProfile = false;
                                            profileSwitcherPopup.editingProfileKey = "";
                                            profileSwitcherPopup.editValidationError = "";
                                        }

                                        background: Rectangle {
                                            radius: 8
                                            color: "#0B1120"
                                            border.width: editProfileField.activeFocus ? 1.5 : 1
                                            border.color: profileSwitcherPopup.editValidationError.length > 0
                                                ? "#F43F5E"
                                                : (editProfileField.activeFocus ? "#38BDF8" : "#22FFFFFF")
                                        }
                                    }

                                    Rectangle {
                                        Layout.preferredHeight: 30
                                        implicitWidth: cancelEditLbl.implicitWidth + 16
                                        radius: 8
                                        color: cancelEditMouse.containsMouse ? "#24FFFFFF" : "#12FFFFFF"
                                        border.width: 1
                                        border.color: cancelEditMouse.containsMouse ? "#44FFFFFF" : "#22FFFFFF"

                                        Label {
                                            id: cancelEditLbl
                                            anchors.centerIn: parent
                                            text: qsTr("Cancel")
                                            font.pixelSize: 11
                                            font.weight: Font.Medium
                                            color: "#E2E8F0"
                                        }

                                        MouseArea {
                                            id: cancelEditMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                profileSwitcherPopup.hasEditingProfile = false;
                                                profileSwitcherPopup.editingProfileKey = "";
                                                profileSwitcherPopup.editValidationError = "";
                                            }
                                        }
                                    }

                                    Rectangle {
                                        Layout.preferredHeight: 30
                                        implicitWidth: saveEditLbl.implicitWidth + 16
                                        radius: 8
                                        color: saveEditMouse.containsMouse ? "#0284C7" : "#0EA5E9"
                                        border.width: 1
                                        border.color: "#7DD3FC"

                                        Label {
                                            id: saveEditLbl
                                            anchors.centerIn: parent
                                            text: qsTr("Save")
                                            font.pixelSize: 11
                                            font.weight: Font.DemiBold
                                            color: "#FFFFFF"
                                        }

                                        MouseArea {
                                            id: saveEditMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: profileSwitcherPopup.submitRenameProfile(profileRow.modelData.key, editProfileField.text)
                                        }
                                    }
                                }

                                Label {
                                    visible: profileSwitcherPopup.editValidationError.length > 0
                                    Layout.fillWidth: true
                                    text: profileSwitcherPopup.editValidationError
                                    font.pixelSize: 11
                                    color: "#FDA4AF"
                                    elide: Text.ElideRight
                                }
                            }

                            // Inline delete confirmation state
                            RowLayout {
                                anchors {
                                    fill: parent
                                    leftMargin: 12
                                    rightMargin: 10
                                }
                                spacing: 8
                                visible: profileRow.confirmingDelete

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1

                                    Label {
                                        Layout.fillWidth: true
                                        text: qsTr("Remove \"%1\"?").arg(profileRow.modelData.label)
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                        color: "#FFE4E6"
                                        elide: Text.ElideRight
                                    }

                                    Label {
                                        text: profileRow.isCurrent
                                            ? qsTr("Switches to %1").arg(consolePane.defaultProfileDisplayLabel)
                                            : qsTr("Deletes saved consoles")
                                        font.pixelSize: 10
                                        color: "#FDA4AF"
                                    }
                                }

                                Rectangle {
                                    Layout.preferredHeight: 28
                                    implicitWidth: cancelDelLbl.implicitWidth + 18
                                    radius: 8
                                    color: cancelDelMouse.containsMouse ? "#24FFFFFF" : "#12FFFFFF"
                                    border.width: 1
                                    border.color: cancelDelMouse.containsMouse ? "#44FFFFFF" : "#22FFFFFF"

                                    Label {
                                        id: cancelDelLbl
                                        anchors.centerIn: parent
                                        text: qsTr("Cancel")
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                        color: "#E2E8F0"
                                    }

                                    MouseArea {
                                        id: cancelDelMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            profileSwitcherPopup.hasPendingDelete = false;
                                            profileSwitcherPopup.pendingDeleteProfile = "";
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.preferredHeight: 28
                                    implicitWidth: confirmDelLbl.implicitWidth + 18
                                    radius: 8
                                    color: confirmDelMouse.containsMouse ? "#E11D48" : "#38F43F5E"
                                    border.width: 1
                                    border.color: confirmDelMouse.containsMouse ? "#FDA4AF" : "#88F43F5E"

                                    Label {
                                        id: confirmDelLbl
                                        anchors.centerIn: parent
                                        text: qsTr("Remove")
                                        font.pixelSize: 11
                                        font.weight: Font.DemiBold
                                        color: "#FFFFFF"
                                    }

                                    MouseArea {
                                        id: confirmDelMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            const key = profileRow.modelData.key;
                                            const wasCurrent = profileRow.isCurrent;
                                            profileSwitcherPopup.hasPendingDelete = false;
                                            profileSwitcherPopup.pendingDeleteProfile = "";
                                            Chiaki.settings.deleteProfile(key);
                                            if (wasCurrent)
                                                Qt.callLater(consolePane.selectFirstVisibleHost);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: "#14FFFFFF"
            }

            // Add Profile button
            Rectangle {
                visible: !profileSwitcherPopup.addingProfile
                Layout.fillWidth: true
                Layout.preferredHeight: 40
                radius: 11
                color: addProfMouse.containsMouse ? "#280EA5E9" : "#140EA5E9"
                border.width: 1
                border.color: addProfMouse.containsMouse ? "#7738BDF8" : "#3638BDF8"

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 8

                    Label {
                        text: "+"
                        font.pixelSize: 16
                        font.weight: Font.Medium
                        color: "#7DD3FC"
                    }

                    Label {
                        text: qsTr("Add Profile")
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        color: "#E0F2FE"
                    }
                }

                MouseArea {
                    id: addProfMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        profileSwitcherPopup.hasPendingDelete = false;
                        profileSwitcherPopup.pendingDeleteProfile = "";
                        profileSwitcherPopup.hasEditingProfile = false;
                        profileSwitcherPopup.editingProfileKey = "";
                        profileSwitcherPopup.editValidationError = "";
                        profileSwitcherPopup.validationError = "";
                        profileSwitcherPopup.addingProfile = true;
                        Qt.callLater(() => newProfileField.forceActiveFocus());
                    }
                }
            }

            // Inline Add Profile form
            ColumnLayout {
                visible: profileSwitcherPopup.addingProfile
                Layout.fillWidth: true
                spacing: 8

                TextField {
                    id: newProfileField
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    font.pixelSize: 13
                    color: "#F8FAFC"
                    placeholderText: qsTr("User name (e.g. Alex)")
                    placeholderTextColor: "#64748B"
                    selectionColor: "#4438BDF8"
                    selectedTextColor: "#FFFFFF"
                    leftPadding: 12
                    rightPadding: 12
                    maximumLength: 32
                    onTextChanged: {
                        if (profileSwitcherPopup.validationError.length > 0)
                            profileSwitcherPopup.validationError = "";
                    }
                    onAccepted: profileSwitcherPopup.submitNewProfile()
                    Keys.onEscapePressed: {
                        profileSwitcherPopup.addingProfile = false;
                        profileSwitcherPopup.validationError = "";
                        newProfileField.text = "";
                    }

                    background: Rectangle {
                        radius: 10
                        color: "#0B1120"
                        border.width: newProfileField.activeFocus ? 1.5 : 1
                        border.color: profileSwitcherPopup.validationError.length > 0
                            ? "#F43F5E"
                            : (newProfileField.activeFocus ? "#38BDF8" : "#22FFFFFF")
                    }
                }

                Label {
                    visible: profileSwitcherPopup.validationError.length > 0
                    Layout.fillWidth: true
                    text: profileSwitcherPopup.validationError
                    font.pixelSize: 11
                    color: "#FDA4AF"
                    wrapMode: Text.WordWrap
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    C.Button {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 34
                        font.pixelSize: 12
                        text: qsTr("Cancel")
                        onClicked: {
                            profileSwitcherPopup.addingProfile = false;
                            profileSwitcherPopup.validationError = "";
                            newProfileField.text = "";
                        }
                    }

                    C.Button {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 34
                        font.pixelSize: 12
                        primary: true
                        text: qsTr("Add & Switch")
                        onClicked: profileSwitcherPopup.submitNewProfile()
                    }
                }
            }
        }
    }
}
