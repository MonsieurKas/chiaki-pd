import QtCore
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Dialogs

import org.chiaki.pd

import "controls" as C

DialogView {
    enum Console {
        PS4,
        PS5
    }
    property int selectedConsole: SettingsDialog.Console.PS5
    property bool quitControllerMapping: true
    property int currentTab: 0
    id: dialog
    title: qsTr("Settings")
    header: ""
    buttonVisible: false
    function flickContainsItem(flick, item) {
        let current = item;
        while (current) {
            if (current === flick || current === flick.contentItem)
                return true;
            current = current.parent;
        }
        return false;
    }
    function flickVisibilityTarget(flick, item) {
        let best = item;
        let current = item;
        while (current && current !== flick && current !== flick.contentItem) {
            if (current.parent === flick.contentItem || (current.parent && current.parent.parent === flick.contentItem))
                break;
            if (current.height > 0 && current.height <= 140 && current.height >= best.height)
                best = current;
            current = current.parent;
        }
        return best;
    }
    function ensureItemVisibleInFlick(flick, item) {
        if (!flick || !item || !flickContainsItem(flick, item))
            return;
        const target = flickVisibilityTarget(flick, item);
        const top = target.mapToItem(flick.contentItem, 0, 0).y;
        const bottom = top + target.height;
        const maxContentY = Math.max(0, flick.contentHeight - flick.height);
        if (top < flick.contentY + 24)
            flick.contentY = Math.max(0, top - 24);
        else if (bottom > flick.contentY + flick.height - 24)
            flick.contentY = Math.min(maxContentY, bottom - flick.height + 24);
    }
    function itemIsInsideNestedScrollable(flick, item) {
        let current = item ? item.parent : null;
        while (current && current !== flick && current !== flick.contentItem) {
            if (current.contentY !== undefined && current.contentHeight !== undefined && current !== flick)
                return true;
            current = current.parent;
        }
        return false;
    }
    function nestedScrollableTarget(flick, item) {
        let current = item;
        while (current && current !== flick && current !== flick.contentItem) {
            if (current.contentY !== undefined && current.contentHeight !== undefined && current !== flick)
                return current;
            current = current.parent;
        }
        return item;
    }
    function ensureActiveFocusVisible() {
        const flick = activeSettingsFlick();
        const window = dialog.Window.window;
        if (!flick || !window || !window.activeFocusItem)
            return;
        const target = itemIsInsideNestedScrollable(flick, window.activeFocusItem)
            ? nestedScrollableTarget(flick, window.activeFocusItem)
            : window.activeFocusItem;
        ensureItemVisibleInFlick(flick, target);
    }
    function scrollFlickKeepingItemVisible(flick, item, delta) {
        if (!flick || !item)
            return;
        const maxContentY = Math.max(0, flick.contentHeight - flick.height);
        if (maxContentY <= 0)
            return;
        flick.contentY = Math.max(0, Math.min(maxContentY, flick.contentY + delta));
    }
    function focusCurrentTabFirstItem() {
        let item = null;
        switch (currentTab) {
        case 0: item = disconnectAction; break;
        case 1: item = upscalerCombo; break;
        case 2: item = consoleSelection; break;
        case 3: item = audioOutDevice; break;
        case 4: item = registerNewButton; break;
        case 5: item = resetAllKeys; break;
        case 6: item = controllerMappingChange; break;
        case 7: item = firstRemoteFocusableItem(); break;
        case 8: item = profile; break;
        }
        if (item)
            item.forceActiveFocus(Qt.TabFocusReason);
    }
    function resetActiveTabScrollAndFocus() {
        const flick = activeSettingsFlick();
        if (flick)
            flick.contentY = 0;
        focusCurrentTabFirstItem();
        Qt.callLater(function() {
            const currentFlick = activeSettingsFlick();
            if (currentFlick)
                currentFlick.contentY = 0;
        });
    }
    StackView.onActivated: Qt.callLater(dialog.resetActiveTabScrollAndFocus)
    function activeSettingsFlick() {
        switch (currentTab) {
        case 0: return generalFlick;
        case 1: return videoFlick;
        case 2: return streamFlick;
        case 3: return audiowifiFlick;
        case 4: return consolesFlick;
        case 5: return keysFlick;
        case 6: return controllersFlick;
        case 7: return remoteFlick;
        case 8: return configFlick;
        default: return null;
        }
    }

    function firstRemoteFocusableItem() {
        if (openPsnLogin.visible)
            return openPsnLogin;
        if (resetPsnTokens.visible)
            return resetPsnTokens;
        if (holePunchGuessingCheckbox.visible)
            return holePunchGuessingCheckbox;
        if (portGuessCountSlider.visible)
            return portGuessCountSlider;
        if (portGuessSocketSlider.visible)
            return portGuessSocketSlider;
        return remoteFlick;
    }
    Keys.onPressed: (event) => {
        if (event.modifiers)
            return;
        switch (event.key) {
        case Qt.Key_PageUp:
            currentTab = (currentTab + 8) % 9;
            event.accepted = true;
            break;
        case Qt.Key_PageDown:
            currentTab = (currentTab + 1) % 9;
            event.accepted = true;
            break;
        case Qt.Key_Up:
        {
            const flick = activeSettingsFlick();
            if (!flick || flick.contentHeight <= flick.height || flick.contentY <= 0.001)
                return;
            flick.flick(0, 500);
            event.accepted = true;
            break;
        }
        case Qt.Key_Down:
        {
            const flick = activeSettingsFlick();
            if (!flick || flick.contentHeight <= flick.height || flick.contentY >= flick.contentHeight - flick.height - 0.001)
                return;
            flick.flick(0, -500);
            event.accepted = true;
            break;
        }
        }
    }

    Item {
        component SettingsScrollBar: ScrollBar {
            id: sbControl
            policy: ScrollBar.AlwaysOn
            interactive: true
            implicitWidth: 10
            padding: 2
            background: Rectangle {
                radius: 5
                color: "#0AFFFFFF"
            }
            contentItem: Rectangle {
                implicitWidth: 6
                radius: 4
                color: sbControl.pressed ? "#CC38BDF8" : (sbControl.hovered ? "#9938BDF8" : "#5594A3B8")
            }
        }

        RowLayout {
            anchors.fill: parent
            spacing: 0

            // Left Navigation Sidebar (Obsidian Spatial Glass)
            Rectangle {
                id: sidebar
                Layout.fillHeight: true
                Layout.preferredWidth: 236
                color: "#E6070A13"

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
                        bottomMargin: 14
                        leftMargin: 14
                        rightMargin: 14
                    }
                    spacing: 3

                    component NavSectionLabel: Label {
                        Layout.leftMargin: 12
                        Layout.topMargin: 10
                        Layout.bottomMargin: 4
                        font.pixelSize: 10
                        font.bold: true
                        font.letterSpacing: 1.6
                        color: "#475569"
                    }

                    component NavItem: Rectangle {
                        property int tabIndex: 0
                        property string label: ""
                        property string glyph: "•"
                        readonly property bool active: dialog.currentTab === tabIndex

                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        radius: 11
                        color: active ? "#1F0EA5E9" : (navMouse.containsMouse ? "#0EFFFFFF" : "transparent")
                        border.width: active ? 1 : 0
                        border.color: "#4838BDF8"

                        Rectangle {
                            width: 3
                            radius: 2
                            anchors {
                                left: parent.left
                                top: parent.top
                                bottom: parent.bottom
                                topMargin: 9
                                bottomMargin: 9
                                leftMargin: 2
                            }
                            color: "#38BDF8"
                            visible: active
                        }

                        RowLayout {
                            anchors {
                                fill: parent
                                leftMargin: 12
                                rightMargin: 12
                            }
                            spacing: 11

                            Rectangle {
                                Layout.preferredWidth: 26
                                Layout.preferredHeight: 26
                                radius: 8
                                color: active ? "#2A38BDF8" : "#0DFFFFFF"
                                border.width: 1
                                border.color: active ? "#5538BDF8" : "#14FFFFFF"

                                Text {
                                    anchors.centerIn: parent
                                    text: glyph
                                    font.pixelSize: 13
                                    color: active ? "#7DD3FC" : (navMouse.containsMouse ? "#E2E8F0" : "#64748B")
                                }
                            }

                            Label {
                                Layout.fillWidth: true
                                text: label
                                font.pixelSize: 14
                                font.weight: active ? Font.DemiBold : Font.Normal
                                color: active ? "#F8FAFC" : (navMouse.containsMouse ? "#E2E8F0" : "#94A3B8")
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            id: navMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: dialog.currentTab = tabIndex
                        }
                    }

                    NavSectionLabel {
                        Layout.topMargin: 0
                        text: qsTr("EXPERIENCE")
                    }
                    NavItem { tabIndex: 0; glyph: "◎"; label: qsTr("General") }
                    NavItem { tabIndex: 1; glyph: "◈"; label: qsTr("Video & Upscaling") }
                    NavItem { tabIndex: 2; glyph: "▸"; label: qsTr("Stream Quality") }
                    NavItem { tabIndex: 3; glyph: "♫"; label: qsTr("Audio & Network") }

                    NavSectionLabel { text: qsTr("HARDWARE") }
                    NavItem { tabIndex: 4; glyph: "▣"; label: qsTr("Consoles") }
                    NavItem { tabIndex: 5; glyph: "▦"; label: qsTr("Keyboard") }
                    NavItem { tabIndex: 6; glyph: "❖"; label: qsTr("Controllers") }

                    NavSectionLabel { text: qsTr("SYSTEM") }
                    NavItem { tabIndex: 7; glyph: "◉"; label: qsTr("Remote / PSN") }
                    NavItem { tabIndex: 8; glyph: "≡"; label: qsTr("Backup & Logs") }

                    Item { Layout.fillHeight: true }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        radius: 10
                        color: "#0AFFFFFF"
                        border.width: 1
                        border.color: "#14FFFFFF"

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 6

                            Image {
                                width: 18
                                height: 18
                                sourceSize: Qt.size(width, height)
                                source: "qrc:/icons/l1.svg"
                                opacity: 0.75
                            }
                            Image {
                                width: 18
                                height: 18
                                sourceSize: Qt.size(width, height)
                                source: "qrc:/icons/r1.svg"
                                opacity: 0.75
                            }
                            Label {
                                text: qsTr("Switch section")
                                font.pixelSize: 12
                                color: "#64748B"
                            }
                        }
                    }
                }
            }

            // Right Content Stack
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                StackLayout {
                    anchors.fill: parent
                    currentIndex: dialog.currentTab
                    onCurrentIndexChanged: {
                        dialog.resetActiveTabScrollAndFocus()
                    }

            Item {
                // General
                Flickable {
                    id: generalFlick
                    anchors.fill: parent
                    clip: true
                    contentWidth: width
                    contentHeight: generalContainer.implicitHeight + 56
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    ScrollBar.vertical: SettingsScrollBar {
                        visible: generalFlick.contentHeight > generalFlick.height
                    }

                    Item {
                        id: generalContainer
                        width: generalFlick.width
                        implicitHeight: generalColumn.implicitHeight

                        ColumnLayout {
                            id: generalColumn
                            anchors {
                                top: parent.top
                                horizontalCenter: parent.horizontalCenter
                                topMargin: 20
                            }
                            width: Math.min(parent.width - 56, 860)
                            spacing: 14

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                Label {
                                    text: qsTr("General")
                                    font.pixelSize: 24
                                    font.bold: true
                                    color: "#f8fafc"
                                }
                                Label {
                                    text: qsTr("Session behavior, quick shortcuts, privacy, and diagnostic logs")
                                    font.pixelSize: 14
                                    color: "#64748b"
                                }
                            }

                            C.SettingsCard {
                                title: qsTr("Session & Power")
                                subtitle: qsTr("Control what happens to your console when you leave or pause Remote Play")

                                C.SettingsRow {
                                    showDivider: false
                                    title: qsTr("Action on Disconnect")
                                    description: qsTr("Choose whether to prompt or put the console to sleep when ending a session")

                                    C.ComboBox {
                                        id: disconnectAction
                                        Layout.preferredWidth: 260
                                        firstInFocusChain: true
                                        model: [qsTr("Do Nothing"), qsTr("Enter Sleep Mode"), qsTr("Ask")]
                                        currentIndex: Chiaki.settings.disconnectAction
                                        onActivated: index => Chiaki.settings.disconnectAction = index
                                    }
                                }

                                C.SettingsRow {
                                    title: qsTr("Action on Suspend")
                                    description: qsTr("Behavior when this device goes to sleep during a stream")

                                    C.ComboBox {
                                        Layout.preferredWidth: 260
                                        model: [qsTr("Do Nothing"), qsTr("Enter Sleep Mode")]
                                        currentIndex: Chiaki.settings.suspendAction
                                        onActivated: index => Chiaki.settings.suspendAction = index
                                    }
                                }

                                C.SettingsRow {
                                    title: qsTr("Audio & Video Streams")
                                    description: qsTr("Disable video or audio output for controller-only or headless setups")

                                    C.ComboBox {
                                        Layout.preferredWidth: 260
                                        model: [qsTr("Audio and Video Enabled"), qsTr("Audio Disabled"), qsTr("Video Disabled"), qsTr("Audio and Video Disabled")]
                                        currentIndex: Chiaki.settings.audioVideoDisabled
                                        onActivated: index => Chiaki.settings.audioVideoDisabled = index
                                    }
                                }
                            }

                            C.SettingsCard {
                                title: qsTr("Privacy & Shortcuts")

                                C.SettingsRow {
                                    showDivider: false
                                    title: qsTr("Streamer Mode")
                                    description: qsTr("Masks IP addresses, console IDs, and PSN URLs in the interface")

                                    C.CheckBox {
                                        id: streamerMode
                                        checked: Chiaki.settings.streamerMode
                                        onToggled: Chiaki.settings.streamerMode = !Chiaki.settings.streamerMode
                                    }
                                }

                                C.SettingsRow {
                                    title: qsTr("In-Stream Menu Shortcut")
                                    description: qsTr("Hold a controller button combo during a stream to open the quick overlay")

                                    C.CheckBox {
                                        id: streamMenu
                                        checked: Chiaki.settings.streamMenuEnabled
                                        onToggled: Chiaki.settings.streamMenuEnabled = !Chiaki.settings.streamMenuEnabled
                                        KeyNavigation.priority: KeyNavigation.BeforeItem
                                        KeyNavigation.up: streamerMode
                                        KeyNavigation.left: streamMenu
                                        KeyNavigation.right: streamMenu
                                        KeyNavigation.down: streamMenuShortcut1.visible ? streamMenuShortcut1 : streamMenu
                                    }
                                }

                                C.SettingsRow {
                                    visible: Chiaki.settings.streamMenuEnabled
                                    title: qsTr("Menu Button Combo")
                                    description: qsTr("Default: L1 + R1 + L3 + R3")

                                    GridLayout {
                                        columns: 2
                                        rowSpacing: 8
                                        columnSpacing: 8

                                        C.ComboBox {
                                            id: streamMenuShortcut1
                                            Layout.preferredWidth: 145
                                            model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Moon"), qsTr("Box"), qsTr("Pyramid"), qsTr("Dpad Left"), qsTr("Dpad Right"), qsTr("Dpad Up"), qsTr("Dpad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                                            currentIndex: Chiaki.settings.streamMenuShortcut1
                                            onActivated: index => Chiaki.settings.streamMenuShortcut1 = index
                                        }
                                        C.ComboBox {
                                            id: streamMenuShortcut2
                                            Layout.preferredWidth: 145
                                            model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Moon"), qsTr("Box"), qsTr("Pyramid"), qsTr("Dpad Left"), qsTr("Dpad Right"), qsTr("Dpad Up"), qsTr("Dpad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                                            currentIndex: Chiaki.settings.streamMenuShortcut2
                                            onActivated: index => Chiaki.settings.streamMenuShortcut2 = index
                                        }
                                        C.ComboBox {
                                            id: streamMenuShortcut3
                                            Layout.preferredWidth: 145
                                            model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Moon"), qsTr("Box"), qsTr("Pyramid"), qsTr("Dpad Left"), qsTr("Dpad Right"), qsTr("Dpad Up"), qsTr("Dpad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                                            currentIndex: Chiaki.settings.streamMenuShortcut3
                                            onActivated: index => Chiaki.settings.streamMenuShortcut3 = index
                                        }
                                        C.ComboBox {
                                            id: streamMenuShortcut4
                                            Layout.preferredWidth: 145
                                            model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Moon"), qsTr("Box"), qsTr("Pyramid"), qsTr("Dpad Left"), qsTr("Dpad Right"), qsTr("Dpad Up"), qsTr("Dpad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                                            currentIndex: Chiaki.settings.streamMenuShortcut4
                                            onActivated: index => Chiaki.settings.streamMenuShortcut4 = index
                                        }
                                    }
                                }

                                C.SettingsRow {
                                    visible: (typeof Chiaki.settings.steamDeckHaptics !== "undefined")
                                    title: qsTr("Steam Deck True Haptics")
                                    description: qsTr("Higher fidelity haptics for Steam Deck (slightly louder)")

                                    C.CheckBox {
                                        checked: (typeof Chiaki.settings.steamDeckHaptics !== "undefined") ? Chiaki.settings.steamDeckHaptics : false
                                        onToggled: Chiaki.settings.steamDeckHaptics = checked
                                    }
                                }

                                C.SettingsRow {
                                    visible: (typeof Chiaki.settings.verticalDeck !== "undefined")
                                    title: qsTr("Steam Deck Vertical Orientation")
                                    description: qsTr("Adjust motion controls for vertical handheld play")

                                    C.CheckBox {
                                        checked: (typeof Chiaki.settings.verticalDeck !== "undefined") ? Chiaki.settings.verticalDeck : false
                                        onToggled: Chiaki.settings.verticalDeck = checked
                                    }
                                }
                            }

                            C.SettingsCard {
                                title: qsTr("Diagnostics")

                                C.SettingsRow {
                                    showDivider: false
                                    title: qsTr("Log Directory")
                                    description: Chiaki.settings.logDirectory

                                    C.Button {
                                        id: openButton
                                        text: qsTr("Open Folder")
                                        onClicked: {
                                            const dir = Chiaki.settings.logDirectory.replace(/\\/g, "/");
                                            Qt.openUrlExternally(dir.startsWith("/") ? ("file://" + dir) : ("file:///" + dir));
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Item {
                // Video
                Flickable {
                    id: videoFlick
                    anchors.fill: parent
                    clip: true
                    contentWidth: width
                    contentHeight: videoContainer.implicitHeight + 56
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    ScrollBar.vertical: SettingsScrollBar {
                        visible: videoFlick.contentHeight > videoFlick.height
                    }

                    Item {
                        id: videoContainer
                        width: videoFlick.width
                        implicitHeight: videoColumn.implicitHeight

                        ColumnLayout {
                            id: videoColumn
                            anchors {
                                top: parent.top
                                horizontalCenter: parent.horizontalCenter
                                topMargin: 20
                            }
                            width: Math.min(parent.width - 56, 860)
                            spacing: 14

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 4

                                    Label {
                                        text: qsTr("Video & Upscaling")
                                        font.pixelSize: 24
                                        font.bold: true
                                        color: "#f8fafc"
                                    }
                                    Label {
                                        text: qsTr("Super resolution upscaling, display behavior, and hardware decoding")
                                        font.pixelSize: 14
                                        color: "#64748b"
                                    }
                                }

                                Rectangle {
                                    radius: 16
                                    implicitWidth: settingsAutoLbl.implicitWidth + 24
                                    implicitHeight: 34
                                    color: settingsAutoMouse.containsMouse ? "#2E0EA5E9" : "#1F0EA5E9"
                                    border.width: 1
                                    border.color: settingsAutoMouse.containsMouse ? "#9938BDF8" : "#6638BDF8"

                                    Label {
                                        id: settingsAutoLbl
                                        anchors.centerIn: parent
                                        text: qsTr("✦ Auto-Optimize")
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: "#7DD3FC"
                                    }

                                    MouseArea {
                                        id: settingsAutoMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            const res = Chiaki.applyAutoOptimize(-1);
                                            if (res && res.summaryText && typeof root.showInfoDialog === "function")
                                                root.showInfoDialog(qsTr("Auto-Optimize Applied"), res.summaryText);
                                        }
                                    }
                                }
                            }

                            C.SettingsCard {
                                title: qsTr("Upscaling & Super Resolution")
                                subtitle: qsTr("Sharpen and upscale 720p/1080p Remote Play streams to 2K or 4K")
                                accentBorder: true
                                badgeText: {
                                    const targets = ["Auto", "1080p", "2K", "4K"];
                                    const t = targets[Chiaki.settings.upscaleTarget] || "Auto";
                                    if (Chiaki.settings.videoPreset === 5) {
                                        if (Chiaki.settings.placeboUpscaler === 15) return t + " • RTX VSR";
                                        if (Chiaki.settings.placeboUpscaler === 14) return t + " • NIS";
                                        if (Chiaki.settings.placeboUpscaler === 11) return t + " • FSR";
                                        if (Chiaki.settings.placeboUpscaler === 12 || Chiaki.settings.placeboUpscaler === 13) return t + " • FSRCNNX";
                                        return t + " • Custom";
                                    }
                                    if (Chiaki.settings.videoPreset === 3 || Chiaki.settings.videoPreset === 4)
                                        return t + " • FSRCNNX";
                                    return t + " • Native";
                                }

                                C.SettingsRow {
                                    showDivider: false
                                    title: qsTr("Upscaler")
                                    description: qsTr("Choose NVIDIA Image Scaling (fast Vulkan), RTX VSR (NVIDIA AI), FSR, or classic filters")

                                    C.ComboBox {
                                        id: upscalerCombo
                                        Layout.preferredWidth: 320
                                        firstInFocusChain: true
                                        model: [
                                            qsTr("Custom"),
                                            qsTr("Nearest"),
                                            qsTr("Bilinear"),
                                            qsTr("Oversample"),
                                            qsTr("Bicubic"),
                                            qsTr("Gaussian"),
                                            qsTr("Catmull Rom"),
                                            qsTr("Lanczos"),
                                            qsTr("EwaLanczos"),
                                            qsTr("EwaLanczosSharp"),
                                            qsTr("EwaLanczosSharpest"),
                                            qsTr("FSR"),
                                            qsTr("FSRCNNX x2 8-0-4-1"),
                                            qsTr("FSRCNNX x2 16-0-4-1"),
                                            qsTr("NIS (NVIDIA Image Scaling)"),
                                            qsTr("RTX Video Super Resolution (Windows)")
                                        ]
                                        currentIndex: Chiaki.settings.placeboUpscaler
                                        onActivated: (index) => {
                                            Chiaki.settings.placeboUpscaler = index;
                                            Chiaki.settings.videoPreset = 5;
                                            Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.Custom;
                                        }
                                    }
                                }

                                C.SettingsRow {
                                    title: qsTr("Target Resolution")
                                    description: qsTr("Pick 2K (2560×1440) or 4K to force supersampled upscaling even in windowed mode")

                                    C.ComboBox {
                                        id: upscaleTargetCombo
                                        Layout.preferredWidth: 320
                                        model: [
                                            qsTr("Auto (Window Size)"),
                                            qsTr("1080p (1920×1080)"),
                                            qsTr("2K / QHD (2560×1440)"),
                                            qsTr("4K / UHD (3840×2160)")
                                        ]
                                        currentIndex: Chiaki.settings.upscaleTarget
                                        onActivated: (index) => {
                                            Chiaki.settings.upscaleTarget = index;
                                        }
                                    }
                                }

                                C.SettingsRow {
                                    title: qsTr("Render Quality Preset")
                                    description: qsTr("Automatically switches to Custom when a dedicated upscaler is selected")

                                    C.ComboBox {
                                        Layout.preferredWidth: 320
                                        model: [qsTr("Fast"), qsTr("Default"), qsTr("High Quality"), qsTr("High Quality + Spatial Upscaling"), qsTr("High Quality + Advanced Spatial Upscaling"), qsTr("Custom")]
                                        currentIndex: Chiaki.settings.videoPreset
                                        onActivated: (index) => {
                                            Chiaki.settings.videoPreset = index;
                                            switch (index) {
                                            case 0: Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.Fast; break;
                                            case 1: Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.Default; break;
                                            case 2: Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.HighQuality; break;
                                            case 3: Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.HighQualitySpatial; break;
                                            case 4: Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.HighQualityAdvancedSpatial; break;
                                            case 5: Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.Custom; break;
                                            }
                                        }
                                    }
                                }

                                C.SettingsRow {
                                    title: qsTr("Chroma Reconstruction (CfL)")
                                    description: qsTr("Reconstructs crisp 4:4:4 chroma from 4:2:0 streams using luma edges (sharpens colored UI & text)")

                                    C.CheckBox {
                                        checked: Chiaki.settings.chromaReconstructionEnabled
                                        onToggled: Chiaki.settings.chromaReconstructionEnabled = checked
                                    }
                                }

                                C.SettingsRow {
                                    title: qsTr("Perceptual Downscaler (SSim)")
                                    description: qsTr("Preserves fine texture when downscaling 2× / 4K supersampled frames to your display")

                                    C.CheckBox {
                                        checked: Chiaki.settings.ssimDownscalerEnabled
                                        onToggled: Chiaki.settings.ssimDownscalerEnabled = checked
                                    }
                                }

                                C.SettingsRow {
                                    title: qsTr("Adaptive Sharpening (CAS)")
                                    description: qsTr("Contrast-adaptive post-sharpening without ringing (skipped when NIS is active)")

                                    RowLayout {
                                        spacing: 12
                                        C.Slider {
                                            Layout.preferredWidth: 200
                                            from: 0
                                            to: 100
                                            stepSize: 5
                                            value: Chiaki.settings.casSharpness
                                            onMoved: Chiaki.settings.casSharpness = Math.round(value)
                                        }
                                        Label {
                                            Layout.preferredWidth: 42
                                            horizontalAlignment: Text.AlignRight
                                            color: "#E2E8F0"
                                            font.pixelSize: 13
                                            text: Chiaki.settings.casSharpness + "%"
                                        }
                                    }
                                }
                            }

                            C.SettingsCard {
                                title: qsTr("Display & Window")

                                C.SettingsRow {
                                    showDivider: false
                                    title: qsTr("Window Mode")
                                    description: qsTr("How the video stream fits your screen or window")

                                    C.ComboBox {
                                        id: windowTypeCombo
                                        Layout.preferredWidth: 320
                                        popup.x: width - popup.width
                                        popup.width: 440
                                        model: [qsTr("Stream Resolution"), qsTr("Custom Resolution"), qsTr("Adjust Resolution Manually"), qsTr("Fullscreen"), qsTr("Zoom [adjust zoom using slider in stream menu]"), qsTr("Stretch")]
                                        currentIndex: Chiaki.settings.windowType
                                        onActivated: (index) => Chiaki.settings.windowType = index
                                    }
                                }

                                C.SettingsRow {
                                    visible: Chiaki.settings.windowType == 1
                                    title: qsTr("Custom Window Size")
                                    description: qsTr("Width × Height in pixels (default 1920 × 1080)")

                                    RowLayout {
                                        spacing: 8
                                        C.TextField {
                                            id: customResolutionWidth
                                            Layout.preferredWidth: 110
                                            text: Chiaki.settings.customResolutionWidth
                                            Material.accent: text && !validate() ? Material.Red : undefined
                                            onEditingFinished: {
                                                if (validate()) {
                                                    Chiaki.settings.customResolutionWidth = parseInt(text);
                                                } else {
                                                    Chiaki.settings.customResolutionWidth = 0;
                                                    text = "";
                                                }
                                            }
                                            function validate() {
                                                var num = parseInt(text);
                                                return num >= 0 && num <= 9999;
                                            }
                                        }
                                        Label {
                                            text: "×"
                                            color: "#64748b"
                                        }
                                        C.TextField {
                                            id: customResolutionHeight
                                            Layout.preferredWidth: 110
                                            text: Chiaki.settings.customResolutionHeight
                                            Material.accent: text && !validate() ? Material.Red : undefined
                                            onEditingFinished: {
                                                if (validate()) {
                                                    Chiaki.settings.customResolutionHeight = parseInt(text);
                                                } else {
                                                    Chiaki.settings.customResolutionHeight = 0;
                                                    text = "";
                                                }
                                            }
                                            function validate() {
                                                var num = parseInt(text);
                                                return num >= 0 && num <= 9999;
                                            }
                                        }
                                    }
                                }

                                C.SettingsRow {
                                    title: qsTr("Double-Click Fullscreen")
                                    description: qsTr("Toggle fullscreen mode when double-clicking the video window")

                                    C.CheckBox {
                                        checked: Chiaki.settings.fullscreenDoubleClick
                                        onToggled: Chiaki.settings.fullscreenDoubleClick = checked
                                    }
                                }

                                C.SettingsRow {
                                    title: qsTr("Hide Cursor During Stream")
                                    description: qsTr("Automatically hide the mouse pointer while streaming")

                                    C.CheckBox {
                                        checked: Chiaki.settings.hideCursor
                                        onToggled: Chiaki.settings.hideCursor = !Chiaki.settings.hideCursor
                                    }
                                }

                                C.SettingsRow {
                                    title: qsTr("Vertical Sync (VSync)")
                                    description: qsTr("Eliminates screen tearing; uncheck for lowest input latency")

                                    C.CheckBox {
                                        checked: Chiaki.settings.vSyncEnabled
                                        onClicked: {
                                            Chiaki.settings.vSyncEnabled = checked
                                            if (Chiaki.window.runtimeRendererBackend === 1 && Chiaki.settings.restartApplication())
                                                Qt.quit()
                                        }
                                    }
                                }

                                C.SettingsRow {
                                    title: qsTr("Display Color & HDR Calibration")
                                    description: qsTr("Configure brightness, peak nits, gamut, and tone mapping")

                                    C.Button {
                                        id: displaySettings
                                        text: qsTr("Configure")
                                        onClicked: root.showDisplaySettingsDialog()
                                        lastInFocusChain: true
                                    }
                                }
                            }

                            C.SettingsCard {
                                id: advancedRenderingCard
                                title: qsTr("Advanced Rendering & Decoder")
                                subtitle: qsTr("Hardware video decoder, graphics backend, and frame pacing")
                                badgeText: qsTr("Advanced")
                                collapsible: true
                                expanded: false
                                onExpandedChanged: {
                                    if (expanded) {
                                        Qt.callLater(function() {
                                            const maxY = Math.max(0, videoFlick.contentHeight - videoFlick.height);
                                            if (maxY > 0)
                                                videoFlick.contentY = Math.min(maxY, advancedRenderingCard.mapToItem(videoFlick.contentItem, 0, 0).y - 20);
                                        });
                                    }
                                }

                                C.SettingsRow {
                                    showDivider: false
                                    title: qsTr("Hardware Decoder")
                                    description: qsTr("Auto selects d3d11va when using RTX VSR, or Vulkan/CUDA otherwise")

                                    RowLayout {
                                        spacing: 14
                                        C.ComboBox {
                                            id: hwDecoderCombo
                                            Layout.preferredWidth: 180
                                            model: Chiaki.settings.availableDecoders
                                            currentIndex: Math.max(0, model.indexOf(Chiaki.settings.decoder))
                                            onActivated: (index) => Chiaki.settings.decoder = index ? model[index] : ""
                                        }
                                        C.CheckBox {
                                            id: zeroCopyCheck
                                            text: qsTr("Zero-Copy")
                                            checked: Chiaki.settings.useZeroCopy
                                            onToggled: Chiaki.settings.useZeroCopy = checked
                                        }
                                    }
                                }

                                C.SettingsRow {
                                    title: qsTr("Renderer Backend")
                                    description: qsTr("Vulkan is recommended; switch to OpenGL if you hit driver issues (requires restart)")

                                    C.ComboBox {
                                        Layout.preferredWidth: 220
                                        model: [qsTr("Vulkan"), qsTr("OpenGL")]
                                        currentIndex: Chiaki.settings.rendererBackend
                                        onActivated: (index) => {
                                            if (index === Chiaki.settings.rendererBackend)
                                                return;
                                            Chiaki.settings.rendererBackend = index;
                                            if (Chiaki.settings.restartApplication())
                                                Qt.quit();
                                        }
                                    }
                                }

                                C.SettingsRow {
                                    visible: Chiaki.settings.rendererBackend == 0
                                    title: qsTr("Vulkan Deferred Swap")
                                    description: qsTr("Defers swapchain presentation off the main render pass")

                                    C.CheckBox {
                                        checked: Chiaki.settings.vulkanDeferredSwap
                                        onToggled: Chiaki.settings.vulkanDeferredSwap = checked
                                    }
                                }

                                C.SettingsRow {
                                    title: qsTr("Frame Delivery")
                                    description: qsTr("Direct Mapping minimizes latency; Frame Queue enables frame mixing")

                                    C.ComboBox {
                                        Layout.preferredWidth: 220
                                        model: [qsTr("Direct Mapping"), qsTr("Frame Queue")]
                                        currentIndex: Chiaki.settings.directFrameMapping ? 0 : 1
                                        onActivated: (index) => {
                                            const direct = index === 0;
                                            if (direct === Chiaki.settings.directFrameMapping)
                                                return;
                                            Chiaki.settings.directFrameMapping = direct;
                                            if (Chiaki.settings.restartApplication())
                                                Qt.quit();
                                        }
                                    }
                                }

                                C.SettingsRow {
                                    visible: !Chiaki.settings.directFrameMapping
                                    title: qsTr("Frame Mixer")
                                    description: qsTr("Temporal frame blending when display refresh differs from stream FPS")

                                    C.ComboBox {
                                        Layout.preferredWidth: 220
                                        model: [qsTr("None"), qsTr("Oversample"), qsTr("Hermite"), qsTr("Linear"), qsTr("Cubic")]
                                        enabled: !Chiaki.settings.directFrameMapping
                                        currentIndex: Chiaki.settings.directFrameMapping ? 0 : Chiaki.settings.placeboFrameMixer
                                        onActivated: index => Chiaki.settings.placeboFrameMixer = index
                                    }
                                }

                                C.SettingsRow {
                                    visible: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.Custom
                                    title: qsTr("Custom libplacebo Shaders & Filters")
                                    description: qsTr("Fine-tune debanding, deinterlacing, color mapping, and downscalers")

                                    C.Button {
                                        id: customRendererSettings
                                        text: qsTr("Open Advanced")
                                        onClicked: root.showPlaceboSettingsDialog()
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Item {
                // Stream
                ColumnLayout {
                    id: streamHeader
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        topMargin: 28
                        leftMargin: 32
                        rightMargin: 32
                    }
                    spacing: 4

                    Label {
                        text: qsTr("Stream Quality")
                        font.pixelSize: 24
                        font.bold: true
                        color: "#f8fafc"
                    }
                    Label {
                        text: qsTr("Resolution, frame rate, bitrate, and codec profiles for PS4 and PS5")
                        font.pixelSize: 14
                        color: "#64748b"
                    }
                }

                Flickable {
                    id: streamFlick
                    anchors {
                        top: streamHeader.bottom
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                        topMargin: 20
                        bottomMargin: 24
                        leftMargin: 24
                        rightMargin: 24
                    }
                    clip: true
                    contentWidth: Math.max(width, streamGrid.width)
                    contentHeight: streamGrid.height + 36
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    ScrollBar.vertical: SettingsScrollBar {
                        visible: streamFlick.contentHeight > streamFlick.height
                    }
                    GridLayout {
                        id: streamGrid
                        anchors {
                            top: parent.top
                            horizontalCenter: parent.horizontalCenter
                        }
                        columns: 3
                        rowSpacing: 10
                        columnSpacing: 20

                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("Settings for:")
                        }


                    C.ComboBox {
                        id: consoleSelection
                        Layout.preferredWidth: 400
                        Layout.alignment: Qt.AlignLeft
                        model: [qsTr("PS4"), qsTr("PS5")]
                        currentIndex: selectedConsole
                        onActivated: (index) => selectedConsole = index
                        firstInFocusChain: true
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                        KeyNavigation.down: {
                            if(selectedConsole == SettingsDialog.Console.PS4)
                                resolutionLocalPS4
                            else
                                resolutionLocalPS5

                        }

                    }

                    Label {
                        Layout.alignment: Qt.AlignRight
                        text: qsTr("")
                    }

                    Label {
                        Layout.alignment: Qt.AlignRight
                        text: qsTr("")
                    }

                    Label {
                        Layout.alignment: Qt.AlignRight
                        text: qsTr("")
                    }

                    Label {
                        Layout.alignment: Qt.AlignRight
                        text: qsTr("")
                    }

                    Label {
                        Layout.alignment: Qt.AlignRight
                        text: qsTr("")
                    }

                    Label {
                        Layout.alignment: Qt.AlignCenter
                        text: qsTr("Local")
                    }

                    Label {
                        Layout.alignment: Qt.AlignCenter
                        text: qsTr("Remote")
                    }

                    Label {
                        Layout.alignment: Qt.AlignRight
                        text: qsTr("Resolution:")
                    }

                    C.ComboBox {
                        id: resolutionLocalPS4
                        Layout.preferredWidth: 400
                        model: [qsTr("360p"), qsTr("540p"), qsTr("720p (Default)"), qsTr("1080p (PS5 and PS4 Pro)")]
                        currentIndex: Chiaki.settings.resolutionLocalPS4 - 1
                        onActivated: (index) => {
                            Chiaki.settings.resolutionLocalPS4 = index + 1
                            Chiaki.settings.bitrateLocalPS4 = 0
                        }
                        visible: selectedConsole == SettingsDialog.Console.PS4
                        KeyNavigation.right: resolutionRemotePS4
                        KeyNavigation.down: fpsLocalPS4
                        KeyNavigation.up: consoleSelection
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                    }

                    C.ComboBox {
                        id: resolutionRemotePS4
                        Layout.preferredWidth: 400
                        model: [qsTr("360p"), qsTr("540p"), qsTr("720p (Default)"), qsTr("1080p (PS5 and PS4 Pro)")]
                        currentIndex: Chiaki.settings.resolutionRemotePS4 - 1
                        onActivated: (index) => {
                            Chiaki.settings.resolutionRemotePS4 = index + 1
                            Chiaki.settings.bitrateRemotePS4 = 0
                        }
                        visible: selectedConsole == SettingsDialog.Console.PS4
                        KeyNavigation.left: resolutionLocalPS4
                        KeyNavigation.down: fpsRemotePS4
                        KeyNavigation.up: consoleSelection
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                    }

                    C.ComboBox {
                        id: resolutionLocalPS5
                        Layout.preferredWidth: 400
                        model: [qsTr("360p"), qsTr("540p"), qsTr("720p"), qsTr("1080p (Default)")]
                        currentIndex: Chiaki.settings.resolutionLocalPS5 - 1
                        onActivated: (index) => {
                            Chiaki.settings.resolutionLocalPS5 = index + 1
                            Chiaki.settings.bitrateLocalPS5 = 0
                        }
                        visible: selectedConsole == SettingsDialog.Console.PS5
                        KeyNavigation.right: resolutionRemotePS5
                        KeyNavigation.up: consoleSelection
                        KeyNavigation.down: fpsLocalPS5
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                    }

                    C.ComboBox {
                        id: resolutionRemotePS5
                        Layout.preferredWidth: 400
                        model: [qsTr("360p"), qsTr("540p"), qsTr("720p (Default)"), qsTr("1080p")]
                        currentIndex: Chiaki.settings.resolutionRemotePS5 - 1
                        onActivated: (index) => {
                            Chiaki.settings.resolutionRemotePS5 = index + 1
                            Chiaki.settings.bitrateRemotePS5 = 0
                        }
                        visible: selectedConsole == SettingsDialog.Console.PS5
                        KeyNavigation.left: resolutionLocalPS5
                        KeyNavigation.up: consoleSelection
                        KeyNavigation.down: fpsRemotePS5
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                    }

                    Label {
                        Layout.alignment: Qt.AlignRight
                        text: qsTr("FPS:")
                    }

                    C.ComboBox {
                        id: fpsLocalPS4
                        Layout.preferredWidth: 400
                        model: [qsTr("30 fps"), qsTr("60 fps (Default)")]
                        currentIndex: (Chiaki.settings.fpsLocalPS4 / 30) - 1
                        onActivated: (index) => Chiaki.settings.fpsLocalPS4 = (index + 1) * 30
                        visible: selectedConsole == SettingsDialog.Console.PS4
                        KeyNavigation.up: resolutionLocalPS4
                        KeyNavigation.right: fpsRemotePS4
                        KeyNavigation.down: bitrateLocalPS4
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                    }

                    C.ComboBox {
                        id: fpsRemotePS4
                        Layout.preferredWidth: 400
                        model: [qsTr("30 fps"), qsTr("60 fps (Default)")]
                        currentIndex: (Chiaki.settings.fpsRemotePS4 / 30) - 1
                        onActivated: (index) => Chiaki.settings.fpsRemotePS4 = (index + 1) * 30
                        visible: selectedConsole == SettingsDialog.Console.PS4
                        KeyNavigation.up: resolutionRemotePS4
                        KeyNavigation.left: fpsLocalPS4
                        KeyNavigation.down: bitrateRemotePS4
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                    }

                    C.ComboBox {
                        id: fpsLocalPS5
                        Layout.preferredWidth: 400
                        model: [qsTr("30 fps"), qsTr("60 fps (Default)")]
                        currentIndex: (Chiaki.settings.fpsLocalPS5 / 30) - 1
                        onActivated: (index) => Chiaki.settings.fpsLocalPS5 = (index + 1) * 30
                        visible: selectedConsole == SettingsDialog.Console.PS5
                        KeyNavigation.up: resolutionLocalPS5
                        KeyNavigation.right: fpsRemotePS5
                        KeyNavigation.down: bitrateLocalPS5
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                    }

                    C.ComboBox {
                        id: fpsRemotePS5
                        Layout.preferredWidth: 400
                        model: [qsTr("30 fps"), qsTr("60 fps (Default)")]
                        currentIndex: (Chiaki.settings.fpsRemotePS5 / 30) - 1
                        onActivated: (index) => Chiaki.settings.fpsRemotePS5 = (index + 1) * 30
                        visible: selectedConsole == SettingsDialog.Console.PS5
                        KeyNavigation.up: resolutionRemotePS5
                        KeyNavigation.left: fpsLocalPS5
                        KeyNavigation.down: bitrateRemotePS5
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                    }

                    Label {
                        Layout.alignment: Qt.AlignRight
                        text: qsTr("Bitrate:")
                    }

                    C.Slider {
                        id: bitrateLocalPS4
                        visible: selectedConsole == SettingsDialog.Console.PS4
                        property var bitrate: {
                            var rate = 0;
                            switch (Chiaki.settings.resolutionLocalPS4) {
                            case 1: rate = 2; break; // 360p
                            case 2: rate = 6; break; // 540p
                            case 3: rate = 10; break; // 720p
                            case 4: rate = 15; break; // 1080p
                            }
                            return rate;
                        }
                        Layout.preferredWidth: 200
                        from: 2
                        to: 100
                        stepSize: 1
                        value: Chiaki.settings.bitrateLocalPS4 / 1000 ? (Chiaki.settings.bitrateLocalPS4 / 1000) : bitrate
                        onMoved: Chiaki.settings.bitrateLocalPS4 = value * 1000;
                        KeyNavigation.up: fpsLocalPS4
                        KeyNavigation.down: bitrateLocalPS4
                        KeyNavigation.priority: KeyNavigation.BeforeItem
                        Label {
                            anchors {
                                left: parent.right
                                verticalCenter: parent.verticalCenter
                                leftMargin: 10
                            }
                            text: (parent.value) + qsTr(" Mbps") + qsTr(" (%1 Mbps)").arg(parent.bitrate.toFixed(0))
                        }
                    }

                    C.Slider {
                        id: bitrateRemotePS4
                        visible: selectedConsole == SettingsDialog.Console.PS4
                        property var bitrate: {
                            var rate = 0;
                            switch (Chiaki.settings.resolutionRemotePS4) {
                            case 1: rate = 2; break; // 360p
                            case 2: rate = 6; break; // 540p
                            case 3: rate = 10; break; // 720p
                            case 4: rate = 15; break; // 1080p
                            }
                            return rate;
                        }
                        Layout.preferredWidth: 200
                        from: 2
                        to: 100
                        stepSize: 1
                        value: Chiaki.settings.bitrateRemotePS4 / 1000 ? (Chiaki.settings.bitrateRemotePS4 / 1000) : bitrate
                        onMoved: Chiaki.settings.bitrateRemotePS4 = value * 1000;
                        KeyNavigation.up: fpsRemotePS4
                        KeyNavigation.down: bitrateRemotePS4
                        KeyNavigation.priority: KeyNavigation.BeforeItem
                        lastInFocusChain: true

                        Label {
                            anchors {
                                left: parent.right
                                verticalCenter: parent.verticalCenter
                                leftMargin: 10
                            }
                            text: (parent.value) + qsTr(" Mbps") + qsTr(" (%1 Mbps)").arg(parent.bitrate.toFixed(0))
                        }
                    }

                    C.Slider {
                        id: bitrateLocalPS5
                        visible: selectedConsole == SettingsDialog.Console.PS5
                        property var bitrate: {
                            var rate = 0;
                            switch (Chiaki.settings.resolutionLocalPS5) {
                            case 1: rate = 2; break; // 360p
                            case 2: rate = 6; break; // 540p
                            case 3: rate = 10; break; // 720p
                            case 4: rate = 15; break; // 1080p
                            }
                            return rate;
                        }
                        Layout.preferredWidth: 200
                        from: 2
                        to: 100
                        stepSize: 1
                        value: Chiaki.settings.bitrateLocalPS5 / 1000 ? (Chiaki.settings.bitrateLocalPS5 / 1000) : bitrate
                        onMoved: Chiaki.settings.bitrateLocalPS5 = value * 1000;
                        KeyNavigation.up: fpsLocalPS5
                        KeyNavigation.down: codecLocalPS5
                        KeyNavigation.priority: KeyNavigation.BeforeItem

                        Label {
                            anchors {
                                left: parent.right
                                verticalCenter: parent.verticalCenter
                                leftMargin: 10
                            }
                            text: (parent.value) + qsTr(" Mbps") + qsTr(" (%1 Mbps)").arg(parent.bitrate.toFixed(0))
                        }
                    }

                    C.Slider {
                        id: bitrateRemotePS5
                        visible: selectedConsole == SettingsDialog.Console.PS5
                        property var bitrate: {
                            var rate = 0;
                            switch (Chiaki.settings.resolutionRemotePS5) {
                            case 1: rate = 2; break; // 360p
                            case 2: rate = 6; break; // 540p
                            case 3: rate = 10; break; // 720p
                            case 4: rate = 15; break; // 1080p
                            }
                            return rate;
                        }
                        Layout.preferredWidth: 200
                        from: 2
                        to: 100
                        stepSize: 1
                        value: Chiaki.settings.bitrateRemotePS5 / 1000 ? (Chiaki.settings.bitrateRemotePS5 / 1000) : bitrate
                        onMoved: Chiaki.settings.bitrateRemotePS5 = value * 1000;
                        KeyNavigation.up: fpsRemotePS5
                        KeyNavigation.down: codecRemotePS5
                        KeyNavigation.priority: KeyNavigation.BeforeItem
                        lastInFocusChain: true

                        Label {
                            anchors {
                                left: parent.right
                                verticalCenter: parent.verticalCenter
                                leftMargin: 10
                            }
                            text: (parent.value) + qsTr(" Mbps") + qsTr(" (%1 Mbps)").arg(parent.bitrate.toFixed(0))
                        }
                    }

                    Label {
                        Layout.alignment: Qt.AlignRight
                        text: qsTr("Codec:")
                        visible: selectedConsole == SettingsDialog.Console.PS5
                    }

                    C.ComboBox {
                        id: codecLocalPS5
                        Layout.preferredWidth: 400
                        property bool openGlBackend: Chiaki.settings.rendererBackend === 1
						model: openGlBackend ? [qsTr("H264"), qsTr("H265 (Default)")] : [qsTr("H264"), qsTr("H265 (Default)"), qsTr("H265 HDR")]
                        currentIndex: Chiaki.settings.codecLocalPS5
                        onActivated: (index) => Chiaki.settings.codecLocalPS5 = index
                        visible: selectedConsole == SettingsDialog.Console.PS5
                        Keys.onReturnPressed: {
                            if (popup.visible) {
                                activated(highlightedIndex);
                                popup.close();
                            } else
                                popup.open();
                        }
                        KeyNavigation.up: bitrateLocalPS5
                        KeyNavigation.right: codecRemotePS5
                        KeyNavigation.down: codecLocalPS5
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                    }

                        C.ComboBox {
                            id: codecRemotePS5
                            Layout.preferredWidth: 400
                        property bool openGlBackend: Chiaki.settings.rendererBackend === 1
                        model: openGlBackend ? [qsTr("H264"), qsTr("H265 (Default)")] : [qsTr("H264"), qsTr("H265 (Default)"), qsTr("H265 HDR")]
                            currentIndex: Chiaki.settings.codecRemotePS5
                            onActivated: (index) => Chiaki.settings.codecRemotePS5 = index
                            visible: selectedConsole == SettingsDialog.Console.PS5
                            lastInFocusChain: true
                            Keys.onReturnPressed: {
                                if (popup.visible) {
                                    activated(highlightedIndex);
                                    popup.close();
                                } else
                                    popup.open();
                            }
                            KeyNavigation.up: bitrateRemotePS5
                            KeyNavigation.left: codecLocalPS5
                            KeyNavigation.priority: {
                                if(!popup.visible)
                                    KeyNavigation.BeforeItem
                                else
                                    KeyNavigation.AfterItem
                            }
                        }
                    }
                }
            }

            Item {
                // Audio and Wifi
                ColumnLayout {
                    id: audiowifiHeader
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        topMargin: 28
                        leftMargin: 32
                        rightMargin: 32
                    }
                    spacing: 4

                    Label {
                        text: qsTr("Audio & Network")
                        font.pixelSize: 24
                        font.bold: true
                        color: "#f8fafc"
                    }
                    Label {
                        text: qsTr("Playback devices, microphone echo cancellation, buffer size, and Wi-Fi stability")
                        font.pixelSize: 14
                        color: "#64748b"
                    }
                }

                Flickable {
                    id: audiowifiFlick
                    anchors {
                        top: audiowifiHeader.bottom
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                        topMargin: 20
                        bottomMargin: 24
                        leftMargin: 24
                        rightMargin: 24
                    }
                    clip: true
                    contentWidth: Math.max(width, audiowifigrid.width)
                    contentHeight: audiowifigrid.height + 36
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    ScrollBar.vertical: SettingsScrollBar {
                        id: audiowifiScrollbar
                        visible: audiowifiFlick.contentHeight > audiowifiFlick.height
                    }
                    GridLayout {
                        id: audiowifigrid
                        columns: 3
                        rowSpacing: 10
                        columnSpacing: 20
                        onVisibleChanged: if (visible) Chiaki.settings.refreshAudioDevices()

                        anchors {
                            top: parent.top
                            horizontalCenter: parent.horizontalCenter
                        }
                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("Output Device:")
                        }

                        C.ComboBox {
                            id: audioOutDevice
                            Layout.preferredWidth: 400
                            popup.x: (width - popup.width) / 2
                            popup.width: Math.min(680, audiowifiFlick.width - 48)
                            popup.font.pixelSize: 16
                            firstInFocusChain: true
                            model: [qsTr("Auto")].concat(Chiaki.settings.availableAudioOutDevices)
                            currentIndex: Math.max(0, model.indexOf(Chiaki.settings.audioOutDevice))
                            onActivated: (index) => Chiaki.settings.audioOutDevice = index ? model[index] : ""
                            KeyNavigation.down: audioInDevice
                            KeyNavigation.priority: popup.visible ? KeyNavigation.AfterItem : KeyNavigation.BeforeItem
                        }

                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("(Auto)")
                        }

                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("Input Device:")
                        }

                        C.ComboBox {
                            id: audioInDevice
                            Layout.preferredWidth: 400
                            popup.x: (width - popup.width) / 2
                            popup.width: Math.min(680, audiowifiFlick.width - 48)
                            popup.font.pixelSize: 16
                            model: [qsTr("Auto")].concat(Chiaki.settings.availableAudioInDevices)
                            currentIndex: Math.max(0, model.indexOf(Chiaki.settings.audioInDevice))
                            onActivated: (index) => Chiaki.settings.audioInDevice = index ? model[index] : ""
                            KeyNavigation.up: audioOutDevice
                            KeyNavigation.down: audioBufferSizeSlider
                            KeyNavigation.priority: popup.visible ? KeyNavigation.AfterItem : KeyNavigation.BeforeItem
                        }

                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("(Auto)")
                        }

                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("Audio Buffer Size:")
                        }

                        C.Slider {
                            id: audioBufferSizeSlider
                            Layout.preferredWidth: 250
                            from: 1
                            to: 10
                            stepSize: 1
                            value: Chiaki.settings.audioBufferSize / 1920 ? (Chiaki.settings.audioBufferSize / 1920) : 5
                            onMoved: Chiaki.settings.audioBufferSize = value * 1920;
                            KeyNavigation.up: audioInDevice

                            Label {
                                anchors {
                                    left: parent.right
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 10
                                }
                                text: {
                                    (parent.value * 10).toFixed(0) + qsTr(" ms")
                                }
                            }
                        }

                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("(50 ms)")
                        }

                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("Audio Volume:")
                        }

                        C.Slider {
                            Layout.preferredWidth: 250
                            from: 0
                            to: 128
                            stepSize: 1
                            value: Chiaki.settings.audioVolume
                            onMoved: Chiaki.settings.audioVolume = value

                            Label {
                                anchors {
                                    left: parent.right
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 10
                                }
                                text: {
                                    ((parent.value / 128.0) * 100).toFixed(0) + qsTr("% volume")
                                }
                            }
                        }

                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("(100%)")
                        }

                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("Start Mic Unmuted:")
                        }

                        C.CheckBox {
                            checked: Chiaki.settings.startMicUnmuted
                            onToggled: Chiaki.settings.startMicUnmuted = checked
                        }

                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("(Unchecked)")
                        }

                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("Speech Processing:")
                            visible: typeof Chiaki.settings.speechProcessing !== "undefined"
                        }

                        C.CheckBox {
                            text: qsTr("Noise suppression + echo cancellation")
                            checked: Chiaki.settings.speechProcessing
                            onToggled: Chiaki.settings.speechProcessing = !Chiaki.settings.speechProcessing
                            visible: typeof Chiaki.settings.speechProcessing !== "undefined"
                        }

                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("(Unchecked)")
                            visible: typeof Chiaki.settings.speechProcessing !== "undefined"
                        }

                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("Noise To Suppress:")
                            visible: if (typeof Chiaki.settings.speechProcessing !== "undefined") {Chiaki.settings.speechProcessing} else {false}
                        }

                        C.Slider {
                            Layout.preferredWidth: 250
                            from: 0
                            to: 60
                            stepSize: 1
                            visible: if (typeof Chiaki.settings.speechProcessing !== "undefined") {Chiaki.settings.speechProcessing} else {false}
                            value: Chiaki.settings.noiseSuppressLevel
                            onMoved: Chiaki.settings.noiseSuppressLevel = value

                            Label {
                                anchors {
                                    left: parent.right
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 10
                                }
                                text: qsTr("%1 dB").arg(parent.value)
                            }
                        }

                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("(6 dB)")
                            visible: if (typeof Chiaki.settings.speechProcessing !== "undefined") {Chiaki.settings.speechProcessing} else {false}
                        }

                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("Echo To Suppress:")
                            visible: if (typeof Chiaki.settings.speechProcessing !== "undefined") {Chiaki.settings.speechProcessing} else {false}
                        }

                        C.Slider {
                            Layout.preferredWidth: 250
                            from: 0
                            to: 60
                            stepSize: 1
                            value: Chiaki.settings.echoSuppressLevel
                            visible: if (typeof Chiaki.settings.speechProcessing !== "undefined") {Chiaki.settings.speechProcessing} else {false}
                            onMoved: Chiaki.settings.echoSuppressLevel = value

                            Label {
                                anchors {
                                    left: parent.right
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 10
                                }
                                text: qsTr("%1 dB").arg(parent.value)
                            }
                        }

                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("(30 dB)")
                            visible: if (typeof Chiaki.settings.speechProcessing !== "undefined") {Chiaki.settings.speechProcessing} else {false}
                        }

                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("Weak Wifi Notification:")
                        }

                        C.Slider {
                            Layout.preferredWidth: 250
                            from: 0
                            to: 100
                            stepSize: 1
                            value: Chiaki.settings.wifiDroppedNotif
                            onMoved: Chiaki.settings.wifiDroppedNotif = value

                            Label {
                                anchors {
                                    left: parent.right
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 10
                                }
                                text: qsTr(">= %1% dropped packets").arg(parent.value)
                            }
                        }

                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("(3%)")
                        }

                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("Packet Loss Reported Max:")
                        }

                        C.Slider {
                            Layout.preferredWidth: 250
                            from: 0
                            to: 100
                            stepSize: 1
                            value: Chiaki.settings.packetLossReportedMax
                            onMoved: Chiaki.settings.packetLossReportedMax = value

                            Label {
                                anchors {
                                    left: parent.right
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 10
                                }
                                text: qsTr("%1% packet loss").arg(parent.value)
                            }
                        }

                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("(5%)")
                        }

                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("Request IDR Frame on FEC Failure")
                        }

                        C.CheckBox {
                            checked: Chiaki.settings.iDROnFECFailureEnabled
                            onToggled: Chiaki.settings.iDROnFECFailureEnabled = !Chiaki.settings.iDROnFECFailureEnabled
                        }

                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("(Unchecked)")
                        }

                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("Show Stream Stats During Gameplay")
                        }

                        C.CheckBox {
                            lastInFocusChain: true
                            checked: Chiaki.settings.showStreamStats
                            onToggled: Chiaki.settings.showStreamStats = !Chiaki.settings.showStreamStats
                        }

                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("(Unchecked)")
                        }
                    }
                }
            }

            Item {
                // Consoles
                ColumnLayout {
                    id: consolesHeader
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        topMargin: 28
                        leftMargin: 32
                        rightMargin: 32
                    }
                    spacing: 4

                    Label {
                        text: qsTr("Consoles")
                        font.pixelSize: 24
                        font.bold: true
                        color: "#f8fafc"
                    }
                    Label {
                        text: qsTr("Manage registered PlayStation consoles, auto-connect, and hidden devices")
                        font.pixelSize: 14
                        color: "#64748b"
                    }
                }

                Flickable {
                    id: consolesFlick
                    anchors {
                        top: consolesHeader.bottom
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                        topMargin: 20
                        bottomMargin: 24
                        leftMargin: 24
                        rightMargin: 24
                    }
                    clip: true
                    contentWidth: Math.max(width, consolesLayout.width)
                    contentHeight: consolesLayout.height + 36
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    ScrollBar.vertical: SettingsScrollBar {
                        visible: consolesFlick.contentHeight > consolesFlick.height
                    }
                    ColumnLayout {
                        id: consolesLayout
                        anchors {
                            top: parent.top
                            horizontalCenter: parent.horizontalCenter
                        }
                        spacing: 10

                        Label {
                            text: ""
                        }

                        Label {
                            text: ""
                        }

                        C.Button {
                            id: registerNewButton
                            Layout.alignment: Qt.AlignHCenter
                            Layout.topMargin: 10
                            topPadding: 26
                            leftPadding: 30
                            rightPadding: 30
                            bottomPadding: 26
                            firstInFocusChain: true
                            text: qsTr("Register New")
                            onClicked: root.showAddConsoleDialog()
                            Material.roundedScale: Material.SmallScale
                        }

                        Label {
                            id: consolesLabel
                            Layout.alignment: Qt.AlignHCenter
                            text: qsTr("Registered Consoles")
                            font.bold: true
                        }

                        ListView {
                            id: consolesView
                            Layout.alignment: Qt.AlignHCenter
                            height: 170
                            onCountChanged: {
                                consolesView.contentHeight = consolesView.count * 80 + consolesView.anchors.topMargin;
                            }
                            keyNavigationEnabled: false
                            width: Math.min(700, consolesFlick.width - 48)
                            ScrollBar.vertical: ScrollBar {
                                id: consolesScrollbar
                                policy: ScrollBar.AlwaysOn
                                visible: consolesView.contentHeight > consolesView.height
                            }
                            clip: true
                            model: Chiaki.settings.registeredHosts
                            delegate: ItemDelegate {
                                text: "%1 (%2, %3)".arg(Chiaki.settings.streamerMode ? "hidden" : modelData.mac).arg(modelData.ps5 ? "PS5" : "PS4").arg(modelData.name)
                                height: 80
                                width: parent ? parent.width : 0
                                leftPadding: autoConnectButton.width + 40

                                CheckBox {
                                    property bool firstInFocusChain: false
                                    property bool lastInFocusChain: false
                                    property bool lastDownInFocusChain: index > consolesView.count + hiddenConsolesView.count - 2

                                    id: autoConnectButton
                                    anchors {
                                        left: parent.left
                                        verticalCenter: parent.verticalCenter
                                        leftMargin: 20
                                    }
                                    text: qsTr("Auto-Connect")
                                    checked: Chiaki.settings.autoConnectMac == modelData.mac
                                    onToggled: Chiaki.settings.autoConnectMac = checked ? modelData.mac : "";

                                    Keys.onPressed: (event) => {
                                        switch (event.key) {
                                        case Qt.Key_Right:
                                            if (!lastInFocusChain) {
                                                let item = nextItemInFocusChain();
                                                if (item)
                                                    item.forceActiveFocus(Qt.TabFocusReason);
                                                event.accepted = true;
                                            }
                                            break;
                                        case Qt.Key_Up:
                                            if (!firstInFocusChain) {
                                                let item = nextItemInFocusChain(false);
                                                if (item) {
                                                    item.forceActiveFocus(Qt.TabFocusReason);
                                                    dialog.ensureItemVisibleInFlick(consolesView, item);
                                                }
                                                let count = index > 0 ? 2: 0;
                                                for(var i = 0; i < count; i++)
                                                {
                                                    let item2 = item.nextItemInFocusChain(false);
                                                    if (item)
                                                    {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        dialog.ensureItemVisibleInFlick(consolesView, item);
                                                        item = item2;
                                                    }
                                                }
                                                event.accepted = true;
                                            }
                                            break;
                                        case Qt.Key_Down:
                                            if (!lastDownInFocusChain) {
                                                let item = nextItemInFocusChain();
                                                if (item) {
                                                    item.forceActiveFocus(Qt.TabFocusReason);
                                                    dialog.ensureItemVisibleInFlick(consolesView, item);
                                                }
                                                let count = 2;
                                                for(var i = 0; i < count; i++)
                                                {
                                                    let item2 = item.nextItemInFocusChain();
                                                    if (item)
                                                    {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        dialog.ensureItemVisibleInFlick(consolesView, item);
                                                        item = item2;
                                                    }
                                                }
                                                event.accepted = true;
                                            }
                                            break;
                                        case Qt.Key_Return:
                                            if (visualFocus) {
                                                toggle();
                                                toggled();
                                            }
                                            event.accepted = true;
                                            break;
                                        }
                                    }
                                }

                                Button {
                                    property bool firstInFocusChain: false
                                    property bool lastInFocusChain: index > consolesView.count + hiddenConsolesView.count - 2
                                    Material.background: visualFocus ? Material.accent : undefined

                                    Component.onDestruction: {
                                        if (visualFocus) {
                                            let item = nextItemInFocusChain();
                                            if (item)
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                        }
                                    }
                                    Keys.onPressed: (event) => {
                                        switch (event.key) {
                                            case Qt.Key_Left:
                                                if (!firstInFocusChain) {
                                                    let item = nextItemInFocusChain(false);
                                                    if (item)
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                    event.accepted = true;
                                                }
                                                break;
                                            case Qt.Key_Up:
                                                if (!firstInFocusChain)
                                                {
                                                    let item = nextItemInFocusChain(false);
                                                    if (item) {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        dialog.ensureItemVisibleInFlick(consolesView, item);
                                                    }
                                                    let count = 2;
                                                    for(var i = 0; i < count; i++)
                                                    {
                                                        let item2 = item.nextItemInFocusChain(false);
                                                        if (item)
                                                        {
                                                            item.forceActiveFocus(Qt.TabFocusReason);
                                                            dialog.ensureItemVisibleInFlick(consolesView, item);
                                                            item = item2;
                                                        }
                                                    }
                                                    event.accepted = true;
                                                }
                                                break;
                                            case Qt.Key_Down:
                                                if (!lastInFocusChain) {
                                                    let item = nextItemInFocusChain();
                                                    if (item) {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        dialog.ensureItemVisibleInFlick(consolesView, item);
                                                    }
                                                    let count = index < consolesView.count - 1 ? 2: 0;
                                                    for(var i = 0; i < count; i++)
                                                    {
                                                        let item2 = item.nextItemInFocusChain();
                                                        if (item)
                                                        {
                                                            item.forceActiveFocus(Qt.TabFocusReason);
                                                            dialog.ensureItemVisibleInFlick(consolesView, item);
                                                            item = item2;
                                                        }
                                                    }
                                                    event.accepted = true;
                                                }
                                                break;
                                            case Qt.Key_Return:
                                                if (visualFocus) {
                                                    clicked();
                                                }
                                                event.accepted = true;
                                                break;
                                        }
                                    }
                                    anchors {
                                        right: parent.right
                                        verticalCenter: parent.verticalCenter
                                        rightMargin: 20
                                    }
                                    text: qsTr("Delete")
                                    onClicked: root.showConfirmDialog(qsTr("Delete Console"), qsTr("Are you sure you want to delete this console?"), () => Chiaki.settings.deleteRegisteredHost(index));
                                    Material.roundedScale: Material.SmallScale
                                    Material.accent: Material.Red
                                }
                            }
                        }

                        Label {
                            id: hiddenConsolesLabel
                            Layout.alignment: Qt.AlignHCenter
                            text: qsTr("Hidden Consoles")
                            font.bold: true
                        }
                        ListView {
                            id: hiddenConsolesView
                            Layout.alignment: Qt.AlignHCenter
                            keyNavigationEnabled: false
                            height: 170
                            onCountChanged: {
                                hiddenConsolesView.contentHeight = hiddenConsolesView.count * 80 + hiddenConsolesView.anchors.topMargin;
                            }
                            clip: true
                            width: Math.min(500, consolesFlick.width - 48)
                            ScrollBar.vertical: ScrollBar {
                                id: hiddenConsolesScrollbar
                                policy: ScrollBar.AlwaysOn
                                visible: hiddenConsolesView.contentHeight > hiddenConsolesView.height
                            }
                            model: Chiaki.hiddenHosts
                            delegate: ItemDelegate {
                                text: "%1 (%2)".arg(Chiaki.settings.streamerMode ? "hidden" : modelData.mac).arg(modelData.name)
                                height: 80
                                width: parent ? parent.width : 0

                                Button {
                                    property bool firstInFocusChain: false
                                    property bool lastInFocusChain: index > hiddenConsolesView.count - 2
                                    Material.background: visualFocus ? Material.accent : undefined

                                    Component.onDestruction: {
                                        if (visualFocus) {
                                            let item = nextItemInFocusChain();
                                            if (item)
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                        }
                                    }
                                    Keys.onPressed: (event) => {
                                        switch (event.key) {
                                            case Qt.Key_Up:
                                                if (!firstInFocusChain)
                                                {
                                                    let item = nextItemInFocusChain(false);
                                                    if (item) {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        dialog.ensureItemVisibleInFlick(hiddenConsolesView, item);
                                                    }
                                                    event.accepted = true;
                                                }
                                                break;
                                            case Qt.Key_Down:
                                                if (!lastInFocusChain) {
                                                    let item = nextItemInFocusChain();
                                                    if (item) {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        dialog.ensureItemVisibleInFlick(hiddenConsolesView, item);
                                                    }
                                                    event.accepted = true;
                                                }
                                                break;
                                            case Qt.Key_Return:
                                                if (visualFocus) {
                                                    clicked();
                                                }
                                                event.accepted = true;
                                                break;
                                        }
                                    }
                                    anchors {
                                        right: parent.right
                                        verticalCenter: parent.verticalCenter
                                        rightMargin: 20
                                    }
                                    text: qsTr("Unhide")
                                    onClicked: root.showConfirmDialog(qsTr("Unhide Console"), qsTr("Are you sure you want to unhide this console?"), () => Chiaki.unhideHost(modelData.mac));
                                    Material.roundedScale: Material.SmallScale
                                    Material.accent: Material.Red
                                }
                            }
                        }
                    }
                }
            }

            Item {
                // Keys
                id: controllerMapping
                ColumnLayout {
                    id: keysHeader
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        topMargin: 28
                        leftMargin: 32
                        rightMargin: 32
                    }
                    spacing: 4

                    Label {
                        text: qsTr("Keyboard Mapping")
                        font.pixelSize: 24
                        font.bold: true
                        color: "#f8fafc"
                    }
                    Label {
                        text: qsTr("Bind keyboard keys to PlayStation controller buttons")
                        font.pixelSize: 14
                        color: "#64748b"
                    }
                }

                Flickable {
                    id: keysFlick
                    anchors {
                        top: keysHeader.bottom
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                        topMargin: 20
                        bottomMargin: 24
                        leftMargin: 24
                        rightMargin: 24
                    }
                    clip: true
                    contentWidth: Math.max(width, keysGrid.width)
                    contentHeight: keysGrid.height + 36
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    function ensureItemVisible(item) {
                        if (!item)
                            return;
                        const top = item.mapToItem(keysGrid, 0, 0).y;
                        const bottom = top + item.height;
                        if (top < contentY)
                            contentY = top;
                        else if (bottom > contentY + height)
                            contentY = bottom - height;
                    }
                    ScrollBar.vertical: SettingsScrollBar {
                        visible: keysFlick.contentHeight > keysFlick.height
                    }
                    GridLayout {
                        id: keysGrid
                        anchors {
                            top: parent.top
                            horizontalCenter: parent.horizontalCenter
                        }
                        columns: 3
                        rowSpacing: 3
                        columnSpacing: 10

                        Button {
                            id: resetAllKeys
                            text: "Reset All Keys"
                            Layout.alignment: Qt.AlignRight
                            property bool firstInFocusChain: true
                            property bool lastInFocusChain: false
                            onClicked: Chiaki.settings.clearKeyMapping()
                            Material.roundedScale: Material.SmallScale
                            Material.background: visualFocus ? Material.accent : undefined
                            onActiveFocusChanged: if (activeFocus) keysFlick.ensureItemVisible(this)

                            Component.onDestruction: {
                                if (visualFocus) {
                                    let item = nextItemInFocusChain();
                                    if (item)
                                        item.forceActiveFocus(Qt.TabFocusReason);
                                }
                            }
                            Keys.onPressed: (event) => {
                                switch (event.key) {
                                case Qt.Key_Down:
                                    if (!lastInFocusChain) {
                                        let item = nextItemInFocusChain();
                                        if (item) {
                                            item.forceActiveFocus(Qt.TabFocusReason);
                                            keysFlick.ensureItemVisible(item);
                                        }
                                        for(var i = 0; i < 3; i++)
                                        {
                                            let item2 = item.nextItemInFocusChain();
                                            if (item)
                                            {
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                keysFlick.ensureItemVisible(item);
                                                item = item2;
                                            }
                                        }
                                        event.accepted = true;
                                    }
                                    break;
                                case Qt.Key_Right:
                                    if (!lastInFocusChain) {
                                        let item = nextItemInFocusChain();
                                        if (item) {
                                            item.forceActiveFocus(Qt.TabFocusReason);
                                            keysFlick.ensureItemVisible(item);
                                        }
                                        event.accepted = true;
                                    }
                                    break;
                                case Qt.Key_Return:
                                    if (visualFocus) {
                                        clicked();
                                    }
                                    event.accepted = true;
                                    break;
                                }
                            }
                        }

                        CheckBox {
                            text: qsTr("Keyboard as controller")
                            checked: {
                                Chiaki.settings.keyboardEnabled
                            }
                            onToggled: Chiaki.settings.keyboardEnabled = checked
                            Layout.alignment: Qt.AlignRight
                            property bool firstInFocusChain: false
                            property bool lastInFocusChain: false
                            Material.roundedScale: Material.SmallScale
                            Material.background: visualFocus ? Material.accent : undefined
                            onActiveFocusChanged: if (activeFocus) keysFlick.ensureItemVisible(this)

                            Component.onDestruction: {
                                if (visualFocus) {
                                    let item = nextItemInFocusChain();
                                    if (item)
                                        item.forceActiveFocus(Qt.TabFocusReason);
                                }
                            }
                            Keys.onPressed: (event) => {
                                switch (event.key) {
                                    case Qt.Key_Left:
                                        if (!firstInFocusChain) {
                                            let item = nextItemInFocusChain(false);
                                            if (item) {
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                keysFlick.ensureItemVisible(item);
                                            }
                                            event.accepted = true;
                                        }
                                        break;
                                    case Qt.Key_Right:
                                        if  (!lastInFocusChain) {
                                            let item = nextItemInFocusChain();
                                            if (item) {
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                keysFlick.ensureItemVisible(item);
                                            }
                                            event.accepted = true;
                                        }
                                        break;
                                    case Qt.Key_Down:
                                        if (!lastInFocusChain) {
                                            let item = nextItemInFocusChain();
                                            if (item) {
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                keysFlick.ensureItemVisible(item);
                                            }
                                            for(var i = 0; i < 3; i++)
                                            {
                                                let item2 = item.nextItemInFocusChain();
                                                if (item)
                                                {
                                                    item.forceActiveFocus(Qt.TabFocusReason);
                                                    keysFlick.ensureItemVisible(item);
                                                    item = item2;
                                                }
                                            }
                                            event.accepted = true;
                                        }
                                        break;
                                    case Qt.Key_Return:
                                        if (visualFocus) {
                                            toggle();
                                            toggled();
                                        }
                                        event.accepted = true;
                                        break;
                                }
                            }
                        }
                        CheckBox {
                            text: qsTr("Enable Mouse Touchpad")
                            checked: {
                                Chiaki.settings.mouseTouchEnabled
                            }
                            onToggled: Chiaki.settings.mouseTouchEnabled = checked
                            Layout.alignment: Qt.AlignRight
                            property bool firstInFocusChain: false
                            property bool lastInFocusChain: false
                            Material.roundedScale: Material.SmallScale
                            Material.background: visualFocus ? Material.accent : undefined
                            onActiveFocusChanged: if (activeFocus) keysFlick.ensureItemVisible(this)

                            Component.onDestruction: {
                                if (visualFocus) {
                                    let item = nextItemInFocusChain();
                                    if (item)
                                        item.forceActiveFocus(Qt.TabFocusReason);
                                }
                            }
                            Keys.onPressed: (event) => {
                                switch (event.key) {
                                    case Qt.Key_Left:
                                        if (!firstInFocusChain) {
                                            let item = nextItemInFocusChain(false);
                                            if (item) {
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                keysFlick.ensureItemVisible(item);
                                            }
                                            event.accepted = true;
                                        }
                                        break;
                                    case Qt.Key_Down:
                                        if (!lastInFocusChain) {
                                            let item = nextItemInFocusChain();
                                            if (item) {
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                keysFlick.ensureItemVisible(item);
                                            }
                                            for(var i = 0; i < 3; i++)
                                            {
                                                let item2 = item.nextItemInFocusChain();
                                                if (item)
                                                {
                                                    item.forceActiveFocus(Qt.TabFocusReason);
                                                    keysFlick.ensureItemVisible(item);
                                                    item = item2;
                                                }
                                            }
                                            event.accepted = true;
                                        }
                                        break;
                                    case Qt.Key_Return:
                                        if (visualFocus) {
                                            toggle();
                                            toggled();
                                        }
                                        event.accepted = true;
                                        break;
                                }
                            }
                        }
                        Repeater {
                            id: chiakiKeys
                            model: Chiaki.settings.controllerMapping

                            RowLayout {
                                spacing: 20

                                Label {
                                    Layout.preferredWidth: 200
                                    horizontalAlignment: Text.AlignRight
                                    text: modelData.buttonName
                                }

                                Button {
                                    property bool firstInFocusChain: false
                                    property bool lastInFocusChain: index == (chiakiKeys.count - 1)
                                    Layout.preferredWidth: 170
                                    Layout.preferredHeight: 52
                                    text: modelData.keyName
                                    Material.roundedScale: Material.SmallScale
                                    Material.background: visualFocus ? Material.accent : undefined
                                    onActiveFocusChanged: if (activeFocus) keysFlick.ensureItemVisible(this)
                                    Component.onDestruction: {
                                        if (visualFocus) {
                                            let item = nextItemInFocusChain();
                                            if (item)
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                        }
                                    }
                                    onClicked: {
                                        keyDialog.show({
                                            value: modelData.buttonValue,
                                            mappingIndex: index,
                                            callback: (name) => text = name,
                                        });
                                    }
                                    Keys.onPressed: (event) => {
                                        switch (event.key) {
                                            case Qt.Key_Left:
                                                if (!firstInFocusChain && ((index % 3) != 0)) {
                                                    let item = nextItemInFocusChain(false);
                                                    if (item) {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        keysFlick.ensureItemVisible(item);
                                                    }
                                                    event.accepted = true;
                                                }
                                                break;
                                            case Qt.Key_Right:
                                                if  (!lastInFocusChain && (index % 3) != 2) {
                                                    let item = nextItemInFocusChain();
                                                    if (item) {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        keysFlick.ensureItemVisible(item);
                                                    }
                                                    event.accepted = true;
                                                }
                                                break;
                                            case Qt.Key_Up:
                                                if (!firstInFocusChain)
                                                {
                                                    let item = nextItemInFocusChain(false);
                                                    if (item) {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        keysFlick.ensureItemVisible(item);
                                                    }
                                                    for(var i = 0; i < 3; i++)
                                                    {
                                                        let item2 = item.nextItemInFocusChain(false);
                                                        if (item)
                                                        {
                                                            item.forceActiveFocus(Qt.TabFocusReason);
                                                            keysFlick.ensureItemVisible(item);
                                                            item = item2;
                                                        }
                                                    }
                                                    event.accepted = true;
                                                }
                                                break;
                                            case Qt.Key_Down:
                                                if (!lastInFocusChain && index < (chiakiKeys.count - 3)) {
                                                    let item = nextItemInFocusChain();
                                                    if (item) {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        keysFlick.ensureItemVisible(item);
                                                    }
                                                    for(var i = 0; i < 3; i++)
                                                    {
                                                        let item2 = item.nextItemInFocusChain();
                                                        if (item)
                                                        {
                                                            item.forceActiveFocus(Qt.TabFocusReason);
                                                            keysFlick.ensureItemVisible(item);
                                                            item = item2;
                                                        }
                                                    }
                                                    event.accepted = true;
                                                }
                                                break;
                                            case Qt.Key_Return:
                                                if (visualFocus) {
                                                    clicked();
                                                }
                                                break;
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Item {
                // Controllers
                ColumnLayout {
                    id: controllersHeader
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        topMargin: 28
                        leftMargin: 32
                        rightMargin: 32
                    }
                    spacing: 4

                    Label {
                        text: qsTr("Controllers")
                        font.pixelSize: 24
                        font.bold: true
                        color: "#f8fafc"
                    }
                    Label {
                        text: qsTr("Button mapping, DualSense haptics, triggers, touchpad, and gyro settings")
                        font.pixelSize: 14
                        color: "#64748b"
                    }
                }

                Flickable {
                    id: controllersFlick
                    anchors {
                        top: controllersHeader.bottom
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                        topMargin: 20
                        bottomMargin: 24
                        leftMargin: 24
                        rightMargin: 24
                    }
                    clip: true
                    contentWidth: Math.max(width, controllersLayout.width)
                    contentHeight: controllersLayout.height + 36
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    ScrollBar.vertical: SettingsScrollBar {
                        id: controllersScrollbar
                        visible: controllersFlick.contentHeight > controllersFlick.height
                    }
                    ColumnLayout {
                        id: controllersLayout
                        anchors {
                            top: parent.top
                            horizontalCenter: parent.horizontalCenter
                        }
                        spacing: 10
                        C.Button {
                            Layout.alignment: Qt.AlignHCenter
                            id: controllerMappingChange
                            firstInFocusChain: true
                            text: "Change Controller Mapping"
                            onClicked: controllerMappingDialog.show({
                                reset: false
                            });
                        }
                        C.Button {
                            Layout.alignment: Qt.AlignHCenter
                            id: controllerMappingReset
                            text: "Reset Controller Mapping"
                            onClicked: controllerMappingDialog.show({
                                reset: true
                            });
                        }

                        RowLayout {
                            spacing: 10
                            Layout.alignment: Qt.AlignHCenter
                            Label {
                                Layout.alignment: Qt.AlignRight
                                text: qsTr("Background Controller Events:")
                            }
                            C.CheckBox {
                                id: backgroundController
                                text: qsTr("Process controller input when application is in background")
                                checked: {
                                    Chiaki.settings.allowJoystickBackgroundEvents
                                }
                                onToggled: Chiaki.settings.allowJoystickBackgroundEvents = checked
                            }

                            Label {
                                Layout.alignment: Qt.AlignRight
                                text: qsTr("(Checked)")
                            }
                        }
                        RowLayout {
                            spacing: 10
                            Layout.alignment: Qt.AlignHCenter
                            Label {
                                Layout.alignment: Qt.AlignRight
                                text: qsTr("Dpad Touchpad Emulation")
                            }
                            C.CheckBox {
                                id: dpadTouch
                                checked: Chiaki.settings.dpadTouchEnabled
                                onToggled: Chiaki.settings.dpadTouchEnabled = !Chiaki.settings.dpadTouchEnabled
                                KeyNavigation.priority: KeyNavigation.BeforeItem
                                KeyNavigation.up: backgroundController
                                KeyNavigation.left: dpadTouch
                                KeyNavigation.right: dpadTouch
                                KeyNavigation.down: {
                                    if(touchIncrement.visible)
                                        touchIncrement
                                    else
                                        posButtons
                                }
                            }

                            Label {
                                Layout.alignment: Qt.AlignRight
                                text: qsTr("(Checked)")
                            }
                        }

                        RowLayout {
                            id: touchIncrementLayout
                            spacing: 10
                            Layout.alignment: Qt.AlignHCenter
                            visible: Chiaki.settings.dpadTouchEnabled
                            Label {
                                Layout.alignment: Qt.AlignRight
                                text: qsTr("Dpad Touch Increment:")
                            }

                            C.Slider {
                                id: touchIncrement
                                Layout.preferredWidth: 250
                                from: 1
                                to: 1079
                                stepSize: 1
                                value: Chiaki.settings.dpadTouchIncrement
                                onMoved: Chiaki.settings.dpadTouchIncrement = value

                                Label {
                                    anchors {
                                        left: parent.right
                                        verticalCenter: parent.verticalCenter
                                        leftMargin: 10
                                    }
                                    text: qsTr("%1 mm").arg(parent.value / 100)
                                }
                                KeyNavigation.priority: KeyNavigation.BeforeItem
                                KeyNavigation.up: dpadTouch
                                KeyNavigation.down: {
                                    if(dpadShortcut1.visible)
                                        dpadShortcut1
                                    else
                                        posButtons;
                                }
                            }

                            Label {
                                Layout.alignment: Qt.AlignRight
                                Layout.leftMargin: 100
                                text: qsTr("(0.3 mm)")
                            }
                        }
                        RowLayout {
                            spacing: 10
                            visible: Chiaki.settings.dpadTouchEnabled
                            Layout.alignment: Qt.AlignHCenter
                            Label {
                                Layout.alignment: Qt.AlignRight
                                text: qsTr("Dpad Regular/Touch Combo:")
                            }

                            C.ComboBox {
                                id: dpadShortcut1
                                implicitContentWidthPolicy: ComboBox.WidestText
                                firstInFocusChain: false
                                model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Moon"), qsTr("Box"), qsTr("Pyramid"), qsTr("Dpad Left"), qsTr("Dpad Right"), qsTr("Dpad Up"), qsTr("Dpad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                                currentIndex: Chiaki.settings.dpadTouchShortcut1
                                onActivated: index => Chiaki.settings.dpadTouchShortcut1 = index
                                KeyNavigation.priority: {
                                    if(!popup.visible)
                                        KeyNavigation.BeforeItem
                                    else
                                        KeyNavigation.AfterItem
                                }
                                KeyNavigation.up: touchIncrement
                                KeyNavigation.down: posButtons
                                KeyNavigation.left: dpadShortcut1
                                KeyNavigation.right: dpadShortcut2
                            }

                            C.ComboBox {
                                id: dpadShortcut2
                                implicitContentWidthPolicy: ComboBox.WidestText
                                firstInFocusChain: false
                                model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Moon"), qsTr("Box"), qsTr("Pyramid"), qsTr("Dpad Left"), qsTr("Dpad Right"), qsTr("Dpad Up"), qsTr("Dpad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                                currentIndex: Chiaki.settings.dpadTouchShortcut2
                                onActivated: index => Chiaki.settings.dpadTouchShortcut2 = index
                                KeyNavigation.priority: {
                                    if(!popup.visible)
                                        KeyNavigation.BeforeItem
                                    else
                                        KeyNavigation.AfterItem
                                }
                                KeyNavigation.up: touchIncrement
                                KeyNavigation.down: posButtons
                                KeyNavigation.left: dpadShortcut1
                                KeyNavigation.right: dpadShortcut3
                            }

                            C.ComboBox {
                                id: dpadShortcut3
                                implicitContentWidthPolicy: ComboBox.WidestText
                                firstInFocusChain: false
                                model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Moon"), qsTr("Box"), qsTr("Pyramid"), qsTr("Dpad Left"), qsTr("Dpad Right"), qsTr("Dpad Up"), qsTr("Dpad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                                currentIndex: Chiaki.settings.dpadTouchShortcut3
                                onActivated: index => Chiaki.settings.dpadTouchShortcut3 = index
                                KeyNavigation.priority: {
                                    if(!popup.visible)
                                        KeyNavigation.BeforeItem
                                    else
                                        KeyNavigation.AfterItem
                                }
                                KeyNavigation.up: touchIncrement
                                KeyNavigation.down: posButtons
                                KeyNavigation.left: dpadShortcut2
                                KeyNavigation.right: dpadShortcut4
                            }

                            C.ComboBox {
                                id: dpadShortcut4
                                implicitContentWidthPolicy: ComboBox.WidestText
                                firstInFocusChain: false
                                model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Moon"), qsTr("Box"), qsTr("Pyramid"), qsTr("Dpad Left"), qsTr("Dpad Right"), qsTr("Dpad Up"), qsTr("Dpad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                                currentIndex: Chiaki.settings.dpadTouchShortcut4
                                onActivated: index => Chiaki.settings.dpadTouchShortcut4 = index
                                KeyNavigation.priority: {
                                    if(!popup.visible)
                                        KeyNavigation.BeforeItem
                                    else
                                        KeyNavigation.AfterItem
                                }
                                KeyNavigation.up: touchIncrement
                                KeyNavigation.down: posButtons
                                KeyNavigation.left: dpadShortcut3
                                KeyNavigation.right: dpadShortcut4
                            }

                            Label {
                                Layout.alignment: Qt.AlignRight
                                text: qsTr("(L1+R1+dpad Up)")
                            }
                        }
                        RowLayout {
                            spacing: 10
                            Layout.alignment: Qt.AlignHCenter
                            Label {
                                Layout.alignment: Qt.AlignRight
                                text: qsTr("Buttons By Position:")
                            }

                            C.CheckBox {
                                id: posButtons
                                text: qsTr("Use buttons by position instead of by label")
                                checked: Chiaki.settings.buttonsByPosition
                                onToggled: Chiaki.settings.buttonsByPosition = checked
                                KeyNavigation.priority: KeyNavigation.BeforeItem
                                KeyNavigation.up: {
                                    if(dpadShortcut1.visible)
                                        dpadShortcut1
                                    else
                                        dpadTouch;
                                }
                                KeyNavigation.down: rumbleHaptics
                                KeyNavigation.left: posButtons
                                KeyNavigation.right: posButtons
                            }

                            Label {
                                Layout.alignment: Qt.AlignRight
                                text: qsTr("(Unchecked)")
                            }
                        }
                        RowLayout {
                            spacing: 10
                            Layout.alignment: Qt.AlignHCenter
                            Label {
                                Layout.alignment: Qt.AlignRight
                                text: qsTr("Rumble Haptics:")
                            }

                            C.ComboBox {
                                id: rumbleHaptics
                                Layout.preferredWidth: 400
                                model: [qsTr("Off"), qsTr("Very Weak"), qsTr("Weak"), qsTr("Normal"), qsTr("Strong"), qsTr("Very Strong")]
                                currentIndex: Chiaki.settings.rumbleHapticsIntensity
                                onActivated: (index) => Chiaki.settings.rumbleHapticsIntensity = index;
                            }

                            Label {
                                Layout.alignment: Qt.AlignRight
                                text: qsTr("(Normal)")
                            }
                        }
                        RowLayout {
                            spacing: 10
                            Layout.alignment: Qt.AlignHCenter
                            Label {
                                Layout.alignment: Qt.AlignRight
                                text: qsTr("True Haptics Intensity:")
                            }

                            C.Slider {
                                id: hapticOverride
                                Layout.preferredWidth: 250
                                from: 0
                                to: 2
                                stepSize: 0.1
                                value: Chiaki.settings.hapticOverride
                                onMoved: Chiaki.settings.hapticOverride = value;
                                lastInFocusChain: true
                                Label {
                                    anchors {
                                        left: parent.right
                                        verticalCenter: parent.verticalCenter
                                        leftMargin: 10
                                    }
                                    text: {
                                        if(parent.value > 0.99 && parent.value < 1.01)
                                            qsTr("console setting")
                                        else
                                            (parent.value * 100).toFixed(0) + qsTr(" % console setting")
                                    }
                                }
                            }

                            Label {
                                Layout.alignment: Qt.AlignRight
                                Layout.leftMargin: 250
                                text: qsTr("(console setting)")
                            }
                        }
                    }
                }
            }

            Item {
                // Remote (PSN and Hole Punching)
                ColumnLayout {
                    id: remoteHeader
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        topMargin: 28
                        leftMargin: 32
                        rightMargin: 32
                    }
                    spacing: 4

                    Label {
                        text: qsTr("Remote / PSN")
                        font.pixelSize: 24
                        font.bold: true
                        color: "#f8fafc"
                    }
                    Label {
                        text: qsTr("PlayStation Network authentication and NAT hole-punching options")
                        font.pixelSize: 14
                        color: "#64748b"
                    }
                }

                Flickable {
                    id: remoteFlick
                    anchors {
                        top: remoteHeader.bottom
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                        topMargin: 20
                        bottomMargin: 24
                        leftMargin: 24
                        rightMargin: 24
                    }
                    clip: true
                    contentWidth: Math.max(width, remoteGrid.width)
                    contentHeight: remoteGrid.y + remoteGrid.height + 36
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    ScrollBar.vertical: SettingsScrollBar {
                        visible: remoteFlick.contentHeight > remoteFlick.height
                    }
                    GridLayout {
                        id: remoteGrid
                        anchors {
                            top: parent.top
                            horizontalCenter: parent.horizontalCenter
                            topMargin: 30
                        }
                        columns: 3
                        rowSpacing: 20
                        columnSpacing: 10

                        C.Button {
                            id: openPsnLogin
                            firstInFocusChain: visible
                            Layout.alignment: Qt.AlignHCenter
                            Layout.columnSpan: 3

                            text: qsTr("Login to PSN")
                            onClicked: {
                                root.showPSNTokenDialog(false)
                            }
                            Material.roundedScale: Material.SmallScale
                            visible: !Chiaki.settings.psnRefreshToken || !Chiaki.settings.psnAuthToken || !Chiaki.settings.psnAuthTokenExpiry || !Chiaki.settings.psnAccountId
                        }

                        C.Button {
                            id: resetPsnTokens
                            topPadding: 26
                            leftPadding: 30
                            rightPadding: 30
                            bottomPadding: 26
                            text: qsTr("Clear PSN Token")
                            firstInFocusChain: !openPsnLogin.visible
                            Layout.alignment: Qt.AlignHCenter
                            Layout.columnSpan: 3
                            onClicked: {
                                Chiaki.settings.psnRefreshToken = ""
                                Chiaki.settings.psnAuthToken = ""
                                Chiaki.settings.psnAuthTokenExpiry = ""
                                Chiaki.settings.psnAccountId = ""
                                openPsnLogin.forceActiveFocus(Qt.TabFocusReason);
                            }
                            Material.roundedScale: Material.SmallScale
                            visible: Chiaki.settings.psnRefreshToken && Chiaki.settings.psnAuthToken && Chiaki.settings.psnAuthTokenExpiry && Chiaki.settings.psnAccountId
                        }


                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("Hole Punching Port Guessing:")
                        }

                        C.CheckBox {
                            id: holePunchGuessingCheckbox
                            text: qsTr("Force STUN port guessing")
                            checked: Chiaki.settings.portGuessingEnabled
                            onToggled: Chiaki.settings.portGuessingEnabled = checked
                        }

                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("(Unchecked)")
                        }

                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("Port Guess Count:")
                        }

                        C.Slider {
                            id: portGuessCountSlider
                            Layout.preferredWidth: 250
                            from: 0
                            to: 75
                            stepSize: 1
                            value: Chiaki.settings.portGuessCount
                            onMoved: Chiaki.settings.portGuessCount = value

                            Label {
                                anchors {
                                    left: parent.right
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 10
                                }
                                text: parent.value + qsTr(" guesses")
                            }
                        }

                        Label {
                            Layout.alignment: Qt.AlignRight
                            Layout.leftMargin: 100
                            text: qsTr("(75)")
                        }

                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("Port Guess Socket Count:")
                        }

                        C.Slider {
                            id: portGuessSocketSlider
                            Layout.preferredWidth: 250
                            from: 0
                            to: 500
                            stepSize: 1
                            value: Chiaki.settings.portGuessSocketCount
                            onMoved: Chiaki.settings.portGuessSocketCount = value
                            lastInFocusChain: true

                            Label {
                                anchors {
                                    left: parent.right
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 10
                                }
                                text: parent.value + qsTr(" sockets")
                            }
                        }

                        Label {
                            Layout.alignment: Qt.AlignRight
                            text: qsTr("(250)")
                            Layout.leftMargin: 100
                        }
                    }
                }
            }

            Item {
                // Config (Options such as Import/Export and Logging)
                ColumnLayout {
                    id: configHeader
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        topMargin: 28
                        leftMargin: 32
                        rightMargin: 32
                    }
                    spacing: 4

                    Label {
                        text: qsTr("Backup & Logs")
                        font.pixelSize: 24
                        font.bold: true
                        color: "#f8fafc"
                    }
                    Label {
                        text: qsTr("Profiles, settings import/export, verbose logging, and application info")
                        font.pixelSize: 14
                        color: "#64748b"
                    }
                }

                Flickable {
                    id: configFlick
                    anchors {
                        top: configHeader.bottom
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                        topMargin: 20
                        bottomMargin: 24
                        leftMargin: 24
                        rightMargin: 24
                    }
                    clip: true
                    contentWidth: Math.max(width, configGrid.width)
                    contentHeight: configGrid.y + configGrid.height + 36
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    ScrollBar.vertical: SettingsScrollBar {
                        visible: configFlick.contentHeight > configFlick.height
                    }
                    GridLayout {
                        id: configGrid
                        anchors {
                            top: parent.top
                            horizontalCenter: parent.horizontalCenter
                            topMargin: 30
                        }
                        columns: 1
                        rowSpacing: 20
                        columnSpacing: 10

                        Label {
                            text: {
                                if(Chiaki.settings.currentProfile)
                                    qsTr("Current Profile: ") + Chiaki.settings.currentProfile
                                else
                                    qsTr("Current Profile: default")
                            }
                        }

                        C.Button {
                            id: profile
                            firstInFocusChain: true
                            text: qsTr("Manage Profiles")
                            onClicked: {
                                root.showProfileDialog()
                            }
                            Material.roundedScale: Material.SmallScale
                        }

                    C.Button {
                        id: exportButton
                        text: qsTr("Export settings to file")
                        onClicked: {
                            Chiaki.settings.exportSettings();
                        }
                        Material.roundedScale: Material.SmallScale
                    }

                    C.Button {
                        id: importButton
                        text: qsTr("Import settings from file")
                        onClicked: {
                            Chiaki.settings.importSettings();
                        }
                        Material.roundedScale: Material.SmallScale
                    }

                    C.Button {
                        id: aboutButton
                        text: qsTr("About Chiaki-pd")
                        onClicked: aboutDialog.open()
                        Material.roundedScale: Material.SmallScale
                    }

                    C.CheckBox {
                        text: qsTr("Sanitize Logs (checked)")
                        checked: Chiaki.settings.logSanitize
                        onToggled: Chiaki.settings.logSanitize = checked
                    }

                        C.CheckBox {
                            text: qsTr("Verbose Logging (unchecked)")
                            checked: Chiaki.settings.logVerbose
                            lastInFocusChain: true
                            onToggled: Chiaki.settings.logVerbose = checked
                        }

                        C.SettingsCard {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 520
                            Layout.topMargin: 8
                            title: qsTr("Support via PayPal")
                            subtitle: qsTr("Scan with your phone camera or PayPal app to send a donation")
                            badgeText: qsTr("PAYPAL")

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 20

                                Rectangle {
                                    Layout.preferredWidth: 156
                                    Layout.preferredHeight: 156
                                    radius: 14
                                    color: "#FFFFFF"
                                    border.width: 1
                                    border.color: "#4438BDF8"

                                    Image {
                                        anchors.centerIn: parent
                                        width: 140
                                        height: 140
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true
                                        sourceSize: Qt.size(140, 140)
                                        source: "qrc:/icons/paypal_donate_qr.png"
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    spacing: 8

                                    Rectangle {
                                        radius: 8
                                        color: "#1F0EA5E9"
                                        border.width: 1
                                        border.color: "#5538BDF8"
                                        implicitWidth: qrTagLbl.implicitWidth + 16
                                        implicitHeight: 22

                                        Label {
                                            id: qrTagLbl
                                            anchors.centerIn: parent
                                            text: qsTr("PAYPAL QR CODE")
                                            font.pixelSize: 10
                                            font.bold: true
                                            font.letterSpacing: 1.2
                                            color: "#7DD3FC"
                                        }
                                    }

                                    Label {
                                        Layout.fillWidth: true
                                        wrapMode: Text.WordWrap
                                        font.pixelSize: 13
                                        color: "#CBD5E1"
                                        text: qsTr("Open PayPal or point your phone camera at the QR code to donate directly.")
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Connections {
            target: dialog.Window.window
            function onActiveFocusItemChanged() {
                dialog.ensureActiveFocusVisible()
            }
        }

        Item {
            Timer {
                id: openTimer
                interval: 100
                running: false
                onTriggered: {
                    if(controllerMappingDialog.resetMapping)
                    {
                        if(!Chiaki.controllerMappingDefaultMapping)
                        {
                            quitControllerMapping = false;
                            Chiaki.controllerMappingReset();
                        }
                        controllerMappingDialog.close();
                    }
                    else
                    {
                        controllerMappingChange.forceActiveFocus(Qt.TabFocusReason);
                        root.showControllerMappingDialog();
                        quitControllerMapping = false;
                        controllerMappingDialog.resetFocus = false;
                        controllerMappingDialog.close();
                    }
                }
            }
                }
            }
        }

        Dialog {
            id: aboutDialog
            parent: Overlay.overlay
            x: Math.round((root.width - width) / 2)
            y: Math.round((root.height - height) / 2)
            title: qsTr("About Chiaki-pd")
            modal: true
            standardButtons: Dialog.Ok
            Material.roundedScale: Material.MediumScale
            onAboutToHide: aboutButton.forceActiveFocus(Qt.TabFocusReason)

            RowLayout {
                spacing: 50
                onVisibleChanged: if (visible) forceActiveFocus(Qt.TabFocusReason)
                Keys.onReturnPressed: aboutDialog.close()
                Keys.onEscapePressed: aboutDialog.close()

                Image {
                    Layout.preferredWidth: 200
                    fillMode: Image.PreserveAspectFit
                    verticalAlignment: Image.AlignTop
                    source: "qrc:icons/chiaki-pd-logo.svg"
                }

                Label {
                    Layout.preferredWidth: 400
                    verticalAlignment: Text.AlignTop
                    wrapMode: Text.Wrap
                    text: "<h1>Chiaki-pd</h1><p>Windows x64 PlayStation Remote Play client (version %1).</p>

                        <p>This program is free software: you can redistribute it and/or modify
                        it under the terms of the GNU Affero General Public License version 3
                        as published by the Free Software Foundation.</p>

                        <p>This program is distributed in the hope that it will be useful,
                        but WITHOUT ANY WARRANTY; without even the implied warranty of
                        MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
                        GNU General Public License for more details.</p>".arg(Qt.application.version)
                }
            }
        }

        Dialog {
            id: keyDialog
            focus: false
            property int buttonValue
            property var buttonCallback
            property var keysIndex
            parent: Overlay.overlay
            x: Math.round((root.width - width) / 2)
            y: Math.round((root.height - height) / 2)
            title: qsTr("Key Capture")
            modal: true
            standardButtons: Dialog.Close
            closePolicy: Popup.CloseOnPressOutside
            onOpened: keyLabel.forceActiveFocus(Qt.TabFocusReason)
            onClosed: {
                let item = chiakiKeys.itemAt(keysIndex)
                if(item)
                {
                    let item2 = item.children[1];
                    if(item2)
                        item2.forceActiveFocus(Qt.TabFocusReason);
                }
                keyLabel.focus = false;
                focus = false;
            }
            Material.roundedScale: Material.MediumScale

            function show(opts) {
                buttonValue = opts.value;
                buttonCallback = opts.callback;
                keysIndex = opts.mappingIndex;
                open();
            }

            Label {
                id: keyLabel
                focus: true
                text: qsTr("Press any key to configure button or click close")
                Keys.onReleased: (event) => {
                    var name = Chiaki.settings.changeControllerKey(keyDialog.buttonValue, event.key);
                    keyDialog.buttonCallback(name);
                    keyDialog.close();
                }
            }
        }

        Dialog {
            id: controllerMappingDialog
            property bool resetFocus: true
            property bool resetMapping: false
            parent: Overlay.overlay
            x: Math.round((root.width - width) / 2)
            y: Math.round((root.height - height) / 2)
            title: qsTr("Controller Capture")
            modal: true
            standardButtons: Dialog.Close
            closePolicy: Popup.CloseOnPressOutside
            onOpened: {
                controllerLabel.forceActiveFocus(Qt.TabFocusReason);
                Chiaki.beginControllerMapping(resetMapping);
            }
            onClosed: {
                if(resetFocus)
                {
                    if(resetMapping)
                        controllerMappingReset.forceActiveFocus(Qt.TabFocusReason);
                    else
                        controllerMappingChange.forceActiveFocus(Qt.TabFocusReason);
                    focus = false;
                }
                else
                {
                    resetFocus = true;
                    focus = false;
                }
                if(quitControllerMapping)
                    Chiaki.controllerMappingQuit();
                else
                    quitControllerMapping = true;
            }
            Material.roundedScale: Material.MediumScale

            function show(opts) {
                resetMapping = opts.reset;
                open();
            }
            Label {
                id: controllerLabel
                text: qsTr("Choose the controller by pressing any button on the controller")
            }
        }

        Dialog {
            id: steamControllerMappingDialog
            property bool resetMapping: false
            parent: Overlay.overlay
            x: Math.round((root.width - width) / 2)
            y: Math.round((root.height - height) / 2)
            title: qsTr("Controller Managed by Steam")
            modal: true
            standardButtons: Dialog.Close
            closePolicy: Popup.NoAutoClose
            onOpened: {
                steamLabel.forceActiveFocus(Qt.TabFocusReason);
            }
            onClosed: {
                if(resetMapping)
                    controllerMappingReset.forceActiveFocus(Qt.TabFocusReason);
                else
                    controllerMappingChange.forceActiveFocus(Qt.TabFocusReason);
                focus = false;
            }
            Material.roundedScale: Material.MediumScale

            Label {
                id: steamLabel
                wrapMode: TextEdit.Wrap
                text: qsTr("This controller is managed by Steam.\nPlease use Steam to map controller or disable Steam Input for the controller before mapping here.")
                Keys.onReturnPressed: steamControllerMappingDialog.close();
                Keys.onEscapePressed: steamControllerMappingDialog.close();
            }
        }

        Connections {
            target: Chiaki

            function onControllerMappingInProgressChanged()
            {
                if(Chiaki.controllerMappingInProgress)
                    openTimer.start();
            }

            function onControllerMappingSteamControllerSelected()
            {
                controllerMappingDialog.resetFocus = false;
                quitControllerMapping = false;
                steamControllerMappingDialog.resetMapping = controllerMappingDialog.resetMapping;
                controllerMappingDialog.close();
                steamControllerMappingDialog.open();
            }
        }
    }
}
