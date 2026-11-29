import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material

import org.chiaki.pd

import "controls" as C

DialogView {
    id: dialog
    title: qsTr("Add PlayStation")
    buttonVisible: false

    property string initialHost: ""
    property string initialMac: ""
    property string initialName: ""
    property bool initialPs5: true
    property string initialDuid: ""

    property int pairingTab: 0
    property bool manualIpMode: false
    property bool showLinkExisting: false
    property bool showManualBase64: false
    property bool showAdvancedOptions: false

    property string selectedMac: ""
    property string selectedAddress: ""
    property string selectedName: ""
    property bool selectedPs5: true
    property int selectedTarget: 1000100
    property string selectedDuid: ""
    property string selectedState: ""

    property string accountIdValue: ""
    property bool lookupInProgress: false
    property string lookupError: ""

    property int targetVersionIndex: 0
    property bool pairingInProgress: false
    property bool pairingSuccess: false
    property string pairingMessage: ""
    property string pairingLog: ""
    property bool showTechnicalLog: false
    property bool initializedSelection: false

    readonly property int selectedTargetCode: {
        if (!showAdvancedOptions)
            return selectedPs5 ? 1000100 : selectedTarget;
        switch (targetVersionIndex) {
        case 1: return 1000;
        case 2: return 900;
        case 3: return 800;
        case 0:
        default: return 1000100;
        }
    }
    readonly property bool isPre7Ps4: selectedTargetCode === 800
    readonly property string effectiveHost: {
        if (manualIpMode)
            return manualHostField.text.trim();
        if (selectedAddress.length > 0)
            return selectedAddress;
        return manualHostField.text.trim();
    }
    readonly property string effectiveAccountId: (showManualBase64 && manualBase64Field.text.trim().length > 0)
        ? manualBase64Field.text.trim()
        : accountIdValue.trim()
    readonly property string cleanPin: pinField.text.replace(/[^0-9]/g, "")
    readonly property bool canPairWithPin: !pairingInProgress
        && effectiveHost.length > 0
        && cleanPin.length === 8
        && cpinField.acceptableInput
        && (isPre7Ps4 ? onlineIdField.text.trim().length > 0 : effectiveAccountId.length > 0)

    function selectLanHost(item) {
        if (!item)
            return;
        manualIpMode = false;
        selectedMac = item.mac || "";
        selectedAddress = item.address || "";
        selectedName = item.name || (item.ps5 ? "PlayStation 5" : "PlayStation 4");
        selectedPs5 = Boolean(item.ps5);
        selectedTarget = item.target || (selectedPs5 ? 1000100 : 1000);
        selectedDuid = item.duid || "";
        selectedState = item.state || "";
        targetVersionIndex = selectedPs5 ? 0 : (selectedTarget === 800 ? 3 : (selectedTarget === 900 ? 2 : 1));
    }

    function syncSelectionFromDiscovery() {
        const lanList = Chiaki.discoveredLanHosts;
        if (selectedMac.length > 0) {
            for (let i = 0; i < lanList.length; ++i) {
                if (lanList[i].mac === selectedMac) {
                    if (!manualIpMode)
                        selectLanHost(lanList[i]);
                    return;
                }
            }
        }
        if (initializedSelection)
            return;

        if (lanList.length > 0) {
            let match = null;
            for (let i = 0; i < lanList.length; ++i) {
                const h = lanList[i];
                if ((initialMac && h.mac === initialMac)
                    || (initialHost && initialHost !== "255.255.255.255" && h.address === initialHost)
                    || (initialName && h.name === initialName)) {
                    match = h;
                    break;
                }
            }
            if (!match) {
                for (let i = 0; i < lanList.length; ++i) {
                    if (!lanList[i].registered) {
                        match = lanList[i];
                        break;
                    }
                }
            }
            if (!match)
                match = lanList[0];
            selectLanHost(match);
            initializedSelection = true;
        } else if (initialHost && initialHost !== "255.255.255.255") {
            manualHostField.text = initialHost;
            manualIpMode = true;
            selectedPs5 = initialPs5;
            selectedTarget = initialPs5 ? 1000100 : 1000;
            targetVersionIndex = initialPs5 ? 0 : 1;
            initializedSelection = true;
        }
    }

    function lookupPsnUsername() {
        const username = usernameLookupField.text.trim();
        if (!username.length || lookupInProgress)
            return;
        lookupInProgress = true;
        lookupError = "";
        const request = new XMLHttpRequest();
        request.onreadystatechange = function() {
            if (request.readyState === XMLHttpRequest.DONE) {
                dialog.lookupInProgress = false;
                if (request.status >= 200 && request.status < 300) {
                    try {
                        const response = JSON.parse(request.responseText);
                        if (response["encoded_id"]) {
                            dialog.accountIdValue = response["encoded_id"];
                            dialog.lookupError = "";
                        } else {
                            dialog.lookupError = response["error"]
                                ? String(response["error"])
                                : qsTr("Username not found or PSN privacy settings hide profile.");
                        }
                    } catch (e) {
                        dialog.lookupError = qsTr("Invalid response from PSN lookup service.");
                    }
                } else {
                    dialog.lookupError = qsTr("Lookup failed (HTTP %1). Try Sign in with PSN instead.").arg(request.status);
                }
            }
        };
        request.open("GET", "https://psn.flipscreen.games/search.php?username=" + encodeURIComponent(username));
        request.send();
    }

    function startPinPairing() {
        if (!canPairWithPin)
            return;
        pairingInProgress = true;
        pairingSuccess = false;
        pairingMessage = qsTr("Pairing with %1...").arg(effectiveHost);
        pairingLog = "";
        showTechnicalLog = false;

        const psnId = isPre7Ps4 ? onlineIdField.text.trim() : effectiveAccountId;
        const ok = Chiaki.registerHost(
            effectiveHost,
            psnId,
            cleanPin,
            cpinField.text.trim(),
            effectiveHost === "255.255.255.255",
            selectedTargetCode,
            function(msg, success, done) {
                if (msg)
                    dialog.pairingLog += msg + "\n";
                if (done) {
                    dialog.pairingInProgress = false;
                    if (success) {
                        dialog.pairingSuccess = true;
                        dialog.pairingMessage = qsTr("PlayStation paired! Returning to PlayStation Hub...");
                        successReturnTimer.start();
                    } else {
                        dialog.pairingSuccess = false;
                        dialog.pairingMessage = qsTr("Pairing failed. Check that the 8-digit PIN is still shown on your console and both devices are on the same LAN.");
                    }
                }
            }
        );
        if (!ok) {
            pairingInProgress = false;
            pairingSuccess = false;
            pairingMessage = qsTr("Unable to start pairing. Please verify your PSN Account ID and 8-digit PIN.");
        }
    }

    StackView.onActivated: {
        Chiaki.discoveryEnabled = true;
        if (!accountIdValue && Chiaki.settings.psnAccountId)
            accountIdValue = Chiaki.settings.psnAccountId;
        if (!initializedSelection && initialDuid.length > 0 && Chiaki.psnSignedIn)
            pairingTab = 1;
        syncSelectionFromDiscovery();
    }

    Item {
        Timer {
            id: successReturnTimer
            interval: 1200
            repeat: false
            onTriggered: dialog.close()
        }

        Connections {
            target: Chiaki

            function onHostsChanged() {
                dialog.syncSelectionFromDiscovery();
            }

            function onPsnTokenChanged() {
                if (Chiaki.settings.psnAccountId)
                    dialog.accountIdValue = Chiaki.settings.psnAccountId;
            }
        }

        Flickable {
            id: addFlick
            anchors.fill: parent
            clip: true
            contentWidth: width
            contentHeight: mainColumn.implicitHeight + 56
            flickableDirection: Flickable.VerticalFlick

        ScrollBar.vertical: ScrollBar {
            policy: ScrollBar.AsNeeded
        }

        ColumnLayout {
            id: mainColumn
            anchors {
                top: parent.top
                horizontalCenter: parent.horizontalCenter
                topMargin: 24
            }
            width: Math.min(parent.width - 56, 780)
            spacing: 16

            // ============================================================
            // STEP 1: DISCOVER ON LOCAL NETWORK (LAN)
            // ============================================================
            C.SettingsCard {
                title: qsTr("1. Select PlayStation on LAN")
                subtitle: qsTr("Automatically scans your local network for PS5 & PS4 consoles")
                accentBorder: !manualIpMode && selectedAddress.length > 0

                RowLayout {
                    Layout.fillWidth: true
                    Layout.bottomMargin: 6
                    spacing: 10

                    Rectangle {
                        radius: 10
                        implicitHeight: 28
                        implicitWidth: scanBadgeRow.implicitWidth + 18
                        color: Chiaki.discoveredLanHosts.length > 0 ? "#1810B981" : "#1838BDF8"
                        border.width: 1
                        border.color: Chiaki.discoveredLanHosts.length > 0 ? "#4410B981" : "#4438BDF8"

                        RowLayout {
                            id: scanBadgeRow
                            anchors.centerIn: parent
                            spacing: 7

                            Rectangle {
                                Layout.preferredWidth: 8
                                Layout.preferredHeight: 8
                                radius: 4
                                color: Chiaki.discoveredLanHosts.length > 0 ? "#10B981" : "#38BDF8"

                                SequentialAnimation on opacity {
                                    loops: Animation.Infinite
                                    running: dialog.visible
                                    NumberAnimation { from: 1.0; to: 0.35; duration: 900; easing.type: Easing.InOutSine }
                                    NumberAnimation { from: 0.35; to: 1.0; duration: 900; easing.type: Easing.InOutSine }
                                }
                            }

                            Label {
                                text: Chiaki.discoveredLanHosts.length > 0
                                    ? qsTr("%1 console(s) found on LAN").arg(Chiaki.discoveredLanHosts.length)
                                    : qsTr("Scanning LAN...")
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                color: Chiaki.discoveredLanHosts.length > 0 ? "#6EE7B7" : "#7DD3FC"
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    C.Button {
                        text: qsTr("↻  Rescan LAN")
                        implicitHeight: 34
                        onClicked: Chiaki.rescanLan()
                    }
                }

                // Discovered LAN Console Cards
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    visible: Chiaki.discoveredLanHosts.length > 0

                    Repeater {
                        model: Chiaki.discoveredLanHosts

                        Rectangle {
                            readonly property bool isSelected: !dialog.manualIpMode && dialog.selectedMac === modelData.mac
                            Layout.fillWidth: true
                            implicitHeight: 68
                            radius: 13
                            color: isSelected ? "#1B2845" : (lanMouse.containsMouse ? "#131C31" : "#0A0F1D")
                            border.width: isSelected ? 1.5 : 1
                            border.color: isSelected ? "#38BDF8" : (lanMouse.containsMouse ? "#2EFFFFFF" : "#14FFFFFF")

                            RowLayout {
                                anchors {
                                    fill: parent
                                    leftMargin: 14
                                    rightMargin: 14
                                }
                                spacing: 14

                                Rectangle {
                                    Layout.preferredWidth: 44
                                    Layout.preferredHeight: 44
                                    radius: 11
                                    color: "#070B14"
                                    border.width: 1
                                    border.color: isSelected ? "#5538BDF8" : "#18FFFFFF"

                                    Image {
                                        anchors.centerIn: parent
                                        width: 30
                                        height: 28
                                        fillMode: Image.PreserveAspectFit
                                        source: "image://svg/console-ps" + (modelData.ps5 ? "5" : "4") + (modelData.state === "standby" ? "#light_standby" : "#light_on")
                                        sourceSize: Qt.size(30, 28)
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Label {
                                        Layout.fillWidth: true
                                        text: modelData.name ? modelData.name : (modelData.ps5 ? "PlayStation 5" : "PlayStation 4")
                                        font.pixelSize: 15
                                        font.bold: true
                                        color: "#F8FAFC"
                                        elide: Text.ElideRight
                                    }

                                    Label {
                                        Layout.fillWidth: true
                                        text: (modelData.ps5 ? "PS5" : "PS4")
                                            + "  ·  "
                                            + (Chiaki.settings.streamerMode ? "IP hidden" : modelData.address)
                                        font.pixelSize: 12
                                        color: "#8899B5"
                                        elide: Text.ElideRight
                                    }
                                }

                                RowLayout {
                                    spacing: 6

                                    Rectangle {
                                        radius: 8
                                        implicitHeight: 24
                                        implicitWidth: stLbl.implicitWidth + 14
                                        color: modelData.state === "standby" ? "#22F59E0B" : "#1A10B981"
                                        border.width: 1
                                        border.color: modelData.state === "standby" ? "#55F59E0B" : "#4410B981"

                                        Label {
                                            id: stLbl
                                            anchors.centerIn: parent
                                            text: modelData.state === "standby" ? qsTr("REST MODE") : qsTr("ONLINE")
                                            font.pixelSize: 10
                                            font.bold: true
                                            color: modelData.state === "standby" ? "#FCD34D" : "#6EE7B7"
                                        }
                                    }

                                    Rectangle {
                                        radius: 8
                                        implicitHeight: 24
                                        implicitWidth: regBadgeLbl.implicitWidth + 14
                                        color: modelData.registered ? "#18FFFFFF" : (modelData.hidden ? "#22F43F5E" : "#1F0EA5E9")
                                        border.width: 1
                                        border.color: modelData.registered ? "#2CFFFFFF" : (modelData.hidden ? "#44F43F5E" : "#5538BDF8")

                                        Label {
                                            id: regBadgeLbl
                                            anchors.centerIn: parent
                                            text: modelData.registered
                                                ? qsTr("PAIRED")
                                                : (modelData.hidden ? qsTr("HIDDEN") : qsTr("READY TO PAIR"))
                                            font.pixelSize: 10
                                            font.bold: true
                                            color: modelData.registered ? "#CBD5E1" : (modelData.hidden ? "#FDA4AF" : "#7DD3FC")
                                        }
                                    }

                                    Rectangle {
                                        visible: Boolean(modelData.duid)
                                        radius: 8
                                        implicitHeight: 24
                                        implicitWidth: psnMatchLbl.implicitWidth + 14
                                        color: "#1B0EA5E9"
                                        border.width: 1
                                        border.color: "#4438BDF8"

                                        Label {
                                            id: psnMatchLbl
                                            anchors.centerIn: parent
                                            text: qsTr("PSN READY")
                                            font.pixelSize: 10
                                            font.bold: true
                                            color: "#7DD3FC"
                                        }
                                    }
                                }
                            }

                            MouseArea {
                                id: lanMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: dialog.selectLanHost(modelData)
                            }
                        }
                    }
                }

                // Empty LAN tip
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: emptyLanLbl.implicitHeight + 18
                    radius: 11
                    color: "#09FFFFFF"
                    border.width: 1
                    border.color: "#12FFFFFF"
                    visible: Chiaki.discoveredLanHosts.length === 0

                    Label {
                        id: emptyLanLbl
                        anchors {
                            fill: parent
                            margins: 10
                        }
                        text: qsTr("No PlayStation detected automatically yet. Make sure your PS5 is powered on or in Rest Mode on the same Wi-Fi/Ethernet network, or enter its IP manually below.")
                        font.pixelSize: 12
                        color: "#8899B5"
                        wrapMode: Text.WordWrap
                    }
                }

                // Expandable Manual IP Address section
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 6
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true

                        Label {
                            text: dialog.manualIpMode ? qsTr("▾  Manual IP / Hostname") : qsTr("▸  Enter IP address manually (if not discovered)")
                            font.pixelSize: 13
                            font.weight: Font.Medium
                            color: manualToggleMouse.containsMouse || dialog.manualIpMode ? "#7DD3FC" : "#94A3B8"

                            MouseArea {
                                id: manualToggleMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    dialog.manualIpMode = !dialog.manualIpMode;
                                    if (dialog.manualIpMode) {
                                        manualHostField.readOnly = false;
                                        manualHostField.forceActiveFocus(Qt.TabFocusReason);
                                    }
                                }
                            }
                        }

                        Item { Layout.fillWidth: true }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: manualBoxCol.implicitHeight + 20
                        radius: 12
                        color: "#0A0F1D"
                        border.width: 1
                        border.color: dialog.manualIpMode ? "#4438BDF8" : "#14FFFFFF"
                        visible: dialog.manualIpMode

                        ColumnLayout {
                            id: manualBoxCol
                            anchors {
                                fill: parent
                                margins: 12
                            }
                            spacing: 10

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                C.TextField {
                                    id: manualHostField
                                    Layout.fillWidth: true
                                    placeholderText: "192.168.0.199"
                                    echoMode: Chiaki.settings.streamerMode ? TextInput.Password : TextInput.Normal
                                }

                                C.Button {
                                    visible: Chiaki.settings.registeredHosts.length > 0
                                    text: dialog.showLinkExisting ? qsTr("Hide Link") : qsTr("Link Registered Console")
                                    onClicked: dialog.showLinkExisting = !dialog.showLinkExisting
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10
                                visible: dialog.showLinkExisting && Chiaki.settings.registeredHosts.length > 0

                                C.ComboBox {
                                    id: linkRegisteredCombo
                                    Layout.fillWidth: true
                                    textRole: "name"
                                    model: {
                                        let m = [];
                                        for (let i = 0; i < Chiaki.settings.registeredHosts.length; ++i) {
                                            const h = Chiaki.settings.registeredHosts[i];
                                            m.push({
                                                name: "%1 (%2)".arg(Chiaki.settings.streamerMode ? "hidden" : h.mac).arg(h.name),
                                                index: i
                                            });
                                        }
                                        return m;
                                    }
                                }

                                C.Button {
                                    text: qsTr("Add Manual Entry")
                                    enabled: manualHostField.text.trim().length > 0 && linkRegisteredCombo.count > 0
                                    onClicked: {
                                        Chiaki.addManualHost(linkRegisteredCombo.model[linkRegisteredCombo.currentIndex].index, manualHostField.text.trim());
                                        dialog.close();
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ============================================================
            // STEP 2: PAIRING METHOD (PIN OR PSN AUTO-PAIR)
            // ============================================================
            C.SettingsCard {
                title: qsTr("2. Choose Pairing Method")
                subtitle: qsTr("Pair with an 8-digit Remote Play PIN on your LAN, or auto-pair via PSN")

                component ModeTab: Rectangle {
                    id: modeTab
                    property string titleText: ""
                    property string subText: ""
                    property bool active: false
                    signal clicked()

                    Layout.fillWidth: true
                    Layout.preferredHeight: 54
                    radius: 12
                    color: active ? "#2238BDF8" : (tabMouse.containsMouse ? "#14FFFFFF" : "#08FFFFFF")
                    border.width: active ? 1.5 : 1
                    border.color: active ? "#7738BDF8" : (tabMouse.containsMouse ? "#2CFFFFFF" : "#14FFFFFF")

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 2

                        Label {
                            Layout.alignment: Qt.AlignHCenter
                            text: modeTab.titleText
                            font.pixelSize: 13
                            font.weight: modeTab.active ? Font.Bold : Font.Medium
                            color: modeTab.active ? "#F0F9FF" : "#CBD5E1"
                        }

                        Label {
                            Layout.alignment: Qt.AlignHCenter
                            text: modeTab.subText
                            font.pixelSize: 11
                            color: modeTab.active ? "#7DD3FC" : "#64748B"
                        }
                    }

                    MouseArea {
                        id: tabMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: modeTab.clicked()
                    }
                }

                // Segmented Tabs
                RowLayout {
                    Layout.fillWidth: true
                    Layout.bottomMargin: 8
                    spacing: 10

                    ModeTab {
                        titleText: qsTr("Remote Play PIN  (LAN)")
                        subText: qsTr("8-digit PIN from PS5 Settings")
                        active: dialog.pairingTab === 0
                        onClicked: dialog.pairingTab = 0
                    }

                    ModeTab {
                        titleText: qsTr("PSN Auto-Pair  (No PIN)")
                        subText: Chiaki.psnSignedIn ? qsTr("Signed in · 1-click pairing") : qsTr("Sign in with PSN account")
                        active: dialog.pairingTab === 1
                        onClicked: dialog.pairingTab = 1
                    }
                }

                // --------------------------------------------------------
                // TAB 0: REMOTE PLAY PIN (LAN)
                // --------------------------------------------------------
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    visible: dialog.pairingTab === 0

                    // PS5 PIN Tip Banner
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: tipCol.implicitHeight + 16
                        radius: 11
                        color: "#120EA5E9"
                        border.width: 1
                        border.color: "#3338BDF8"

                        ColumnLayout {
                            id: tipCol
                            anchors {
                                fill: parent
                                leftMargin: 12
                                rightMargin: 12
                                topMargin: 8
                                bottomMargin: 8
                            }
                            spacing: 4

                            Label {
                                Layout.fillWidth: true
                                text: qsTr("On your PS5, open Settings → System → Remote Play → Link Device to view your 8-digit PIN.")
                                font.pixelSize: 12
                                color: "#BAE6FD"
                                wrapMode: Text.WordWrap
                            }

                            Label {
                                Layout.fillWidth: true
                                visible: !dialog.manualIpMode && dialog.selectedState === "standby"
                                text: qsTr("Note: Your selected console is in Rest Mode — wake it with your controller or TV first so it can display the Link Device PIN.")
                                font.pixelSize: 12
                                color: "#FCD34D"
                                wrapMode: Text.WordWrap
                            }
                        }
                    }

                    // PSN Account Identification (Hidden for pre-7.0 PS4)
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: psnAcctCol.implicitHeight + 20
                        radius: 12
                        color: "#09FFFFFF"
                        border.width: 1
                        border.color: "#16FFFFFF"
                        visible: !dialog.isPre7Ps4

                        ColumnLayout {
                            id: psnAcctCol
                            anchors {
                                fill: parent
                                margins: 12
                            }
                            spacing: 10

                            // Ready state
                            RowLayout {
                                Layout.fillWidth: true
                                visible: dialog.accountIdValue.length > 0 && !dialog.showManualBase64
                                spacing: 10

                                Rectangle {
                                    radius: 9
                                    implicitHeight: 28
                                    implicitWidth: acctReadyLbl.implicitWidth + 18
                                    color: "#1B10B981"
                                    border.width: 1
                                    border.color: "#4410B981"

                                    Label {
                                        id: acctReadyLbl
                                        anchors.centerIn: parent
                                        text: qsTr("✓  PSN Account Ready")
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: "#6EE7B7"
                                    }
                                }

                                Label {
                                    Layout.fillWidth: true
                                    text: Chiaki.settings.streamerMode
                                        ? qsTr("Account ID: hidden")
                                        : qsTr("Account ID: %1").arg(dialog.accountIdValue)
                                    font.pixelSize: 12
                                    color: "#94A3B8"
                                    elide: Text.ElideRight
                                }

                                C.Button {
                                    text: qsTr("Change")
                                    implicitHeight: 34
                                    onClicked: {
                                        dialog.accountIdValue = "";
                                        dialog.lookupError = "";
                                        dialog.showManualBase64 = false;
                                    }
                                }
                            }

                            // Lookup / Sign-in state
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                visible: dialog.accountIdValue.length === 0 || dialog.showManualBase64

                                Label {
                                    text: qsTr("PSN Account (required once to pair with your console profile)")
                                    font.pixelSize: 13
                                    font.weight: Font.Medium
                                    color: "#F1F5F9"
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    C.TextField {
                                        id: usernameLookupField
                                        Layout.fillWidth: true
                                        placeholderText: qsTr("Enter PSN Online Username (e.g. PlayerOne)")
                                        echoMode: Chiaki.settings.streamerMode ? TextInput.Password : TextInput.Normal
                                        onAccepted: dialog.lookupPsnUsername()
                                    }

                                    C.Button {
                                        text: dialog.lookupInProgress ? qsTr("Searching...") : qsTr("Find ID")
                                        enabled: !dialog.lookupInProgress && usernameLookupField.text.trim().length > 0
                                        onClicked: dialog.lookupPsnUsername()
                                    }

                                    C.Button {
                                        text: qsTr("Sign in with PSN")
                                        onClicked: root.showPSNTokenDialog(false, true)
                                    }
                                }

                                Label {
                                    Layout.fillWidth: true
                                    visible: dialog.lookupError.length > 0
                                    text: dialog.lookupError
                                    font.pixelSize: 12
                                    color: "#FDA4AF"
                                    wrapMode: Text.WordWrap
                                }

                                Label {
                                    text: dialog.showManualBase64 ? qsTr("▾  Hide Base64 Account-ID") : qsTr("▸  Or enter Base64 Account-ID manually")
                                    font.pixelSize: 12
                                    color: base64ToggleMouse.containsMouse ? "#7DD3FC" : "#64748B"

                                    MouseArea {
                                        id: base64ToggleMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: dialog.showManualBase64 = !dialog.showManualBase64
                                    }
                                }

                                C.TextField {
                                    id: manualBase64Field
                                    Layout.fillWidth: true
                                    visible: dialog.showManualBase64
                                    placeholderText: qsTr("Base64 PSN Account-ID (8 bytes encoded)")
                                    echoMode: Chiaki.settings.streamerMode ? TextInput.Password : TextInput.Normal
                                }
                            }
                        }
                    }

                    // Pre-7.0 PS4 Online ID row
                    C.SettingsRow {
                        visible: dialog.isPre7Ps4
                        showDivider: false
                        title: qsTr("PSN Online-ID")
                        description: qsTr("Case-sensitive PSN username (PS4 firmware < 7.0 only)")

                        C.TextField {
                            id: onlineIdField
                            Layout.preferredWidth: 260
                            placeholderText: qsTr("username")
                            echoMode: Chiaki.settings.streamerMode ? TextInput.Password : TextInput.Normal
                        }
                    }

                    // 8-digit Remote Play PIN
                    C.SettingsRow {
                        showDivider: false
                        title: qsTr("Remote Play PIN")
                        description: qsTr("8-digit PIN shown on your PlayStation (%1 / 8 digits)").arg(dialog.cleanPin.length)

                        C.TextField {
                            id: pinField
                            Layout.preferredWidth: 260
                            placeholderText: "12345678"
                            maximumLength: 12
                            echoMode: Chiaki.settings.streamerMode ? TextInput.Password : TextInput.Normal
                            onAccepted: if (dialog.canPairWithPin) dialog.startPinPairing()
                        }
                    }

                    // Advanced Console Options (Collapsed by default)
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Label {
                            text: dialog.showAdvancedOptions ? qsTr("▾  Advanced Console Options") : qsTr("▸  Advanced Console Options (PS4 firmware / Console passcode)")
                            font.pixelSize: 12
                            color: advToggleMouse.containsMouse ? "#7DD3FC" : "#64748B"

                            MouseArea {
                                id: advToggleMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: dialog.showAdvancedOptions = !dialog.showAdvancedOptions
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: advCol.implicitHeight + 16
                            radius: 12
                            color: "#080D1A"
                            border.width: 1
                            border.color: "#14FFFFFF"
                            visible: dialog.showAdvancedOptions

                            ColumnLayout {
                                id: advCol
                                anchors {
                                    fill: parent
                                    margins: 12
                                }
                                spacing: 4

                                C.SettingsRow {
                                    showDivider: false
                                    title: qsTr("Console Model / Firmware")
                                    description: qsTr("Automatically detected for LAN consoles (defaults to PS5)")

                                    C.ComboBox {
                                        id: targetCombo
                                        Layout.preferredWidth: 240
                                        model: [
                                            qsTr("PlayStation 5"),
                                            qsTr("PS4 Firmware >= 8.0"),
                                            qsTr("PS4 Firmware 7.0 – 7.9"),
                                            qsTr("PS4 Firmware < 7.0")
                                        ]
                                        currentIndex: dialog.targetVersionIndex
                                        onActivated: (idx) => dialog.targetVersionIndex = idx
                                    }
                                }

                                C.SettingsRow {
                                    title: qsTr("Console Login Passcode (Optional)")
                                    description: qsTr("4-digit user login passcode if configured on your console")

                                    C.TextField {
                                        id: cpinField
                                        Layout.preferredWidth: 240
                                        placeholderText: qsTr("Optional 4 digits")
                                        echoMode: Chiaki.settings.streamerMode ? TextInput.Password : TextInput.Normal
                                        validator: RegularExpressionValidator { regularExpression: /^$|[0-9]{4}/ }
                                    }
                                }
                            }
                        }
                    }

                    // Inline Pairing Status & Result Banner
                    Rectangle {
                        Layout.fillWidth: true
                        visible: dialog.pairingInProgress || dialog.pairingMessage.length > 0
                        implicitHeight: statusCol.implicitHeight + 18
                        radius: 12
                        color: dialog.pairingSuccess ? "#1810B981" : (dialog.pairingInProgress ? "#180EA5E9" : "#1CF43F5E")
                        border.width: 1
                        border.color: dialog.pairingSuccess ? "#5510B981" : (dialog.pairingInProgress ? "#5538BDF8" : "#55F43F5E")

                        ColumnLayout {
                            id: statusCol
                            anchors {
                                fill: parent
                                margins: 12
                            }
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                BusyIndicator {
                                    visible: dialog.pairingInProgress
                                    running: dialog.pairingInProgress
                                    Layout.preferredWidth: 20
                                    Layout.preferredHeight: 20
                                }

                                Label {
                                    Layout.fillWidth: true
                                    text: dialog.pairingMessage
                                    font.pixelSize: 13
                                    font.weight: Font.Medium
                                    color: dialog.pairingSuccess ? "#6EE7B7" : (dialog.pairingInProgress ? "#BAE6FD" : "#FDA4AF")
                                    wrapMode: Text.WordWrap
                                }

                                C.Button {
                                    visible: dialog.pairingLog.length > 0 && !dialog.pairingInProgress
                                    implicitHeight: 30
                                    text: dialog.showTechnicalLog ? qsTr("Hide Log") : qsTr("View Log")
                                    onClicked: dialog.showTechnicalLog = !dialog.showTechnicalLog
                                }
                            }

                            Label {
                                Layout.fillWidth: true
                                visible: dialog.showTechnicalLog && dialog.pairingLog.length > 0
                                text: dialog.pairingLog
                                font.pixelSize: 11
                                color: "#CBD5E1"
                                wrapMode: Text.Wrap
                            }
                        }
                    }

                    // Primary Pair Button
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 4
                        spacing: 12

                        Label {
                            Layout.fillWidth: true
                            text: dialog.effectiveHost.length > 0
                                ? qsTr("Target: %1").arg(Chiaki.settings.streamerMode ? "IP hidden" : dialog.effectiveHost)
                                : qsTr("Select a LAN console above or enter an IP manually")
                            font.pixelSize: 12
                            color: "#7C8BA6"
                            elide: Text.ElideRight
                        }

                        C.Button {
                            primary: true
                            implicitWidth: 190
                            implicitHeight: 44
                            enabled: dialog.canPairWithPin
                            text: dialog.pairingInProgress ? qsTr("Pairing...") : qsTr("Pair PlayStation")
                            onClicked: dialog.startPinPairing()
                        }
                    }
                }

                // --------------------------------------------------------
                // TAB 1: PSN AUTO-PAIR (NO PIN)
                // --------------------------------------------------------
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    visible: dialog.pairingTab === 1

                    // Signed-out prompt
                    Rectangle {
                        Layout.fillWidth: true
                        visible: !Chiaki.psnSignedIn
                        implicitHeight: psnPromptCol.implicitHeight + 28
                        radius: 14
                        color: "#100EA5E9"
                        border.width: 1
                        border.color: "#3838BDF8"

                        ColumnLayout {
                            id: psnPromptCol
                            anchors {
                                fill: parent
                                margins: 16
                            }
                            spacing: 10

                            Label {
                                Layout.fillWidth: true
                                text: qsTr("Sign in with PlayStation Network to auto-pair without a PIN")
                                font.pixelSize: 15
                                font.bold: true
                                color: "#F8FAFC"
                                wrapMode: Text.WordWrap
                            }

                            Label {
                                Layout.fillWidth: true
                                text: qsTr("Chiaki-pd will automatically fetch your PSN consoles and link your PS5 over the network or remotely outside your home — no 8-digit PIN required.")
                                font.pixelSize: 13
                                color: "#94A3B8"
                                wrapMode: Text.WordWrap
                            }

                            RowLayout {
                                Layout.topMargin: 4
                                spacing: 10

                                C.Button {
                                    primary: true
                                    implicitHeight: 42
                                    text: qsTr("Sign in to PlayStation Network")
                                    onClicked: root.showPSNTokenDialog(false, true)
                                }
                            }
                        }
                    }

                    // Signed-in state
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        visible: Chiaki.psnSignedIn

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                radius: 10
                                implicitHeight: 28
                                implicitWidth: psnOkLbl.implicitWidth + 18
                                color: "#1A10B981"
                                border.width: 1
                                border.color: "#4410B981"

                                Label {
                                    id: psnOkLbl
                                    anchors.centerIn: parent
                                    text: qsTr("✓  Signed in to PSN")
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: "#6EE7B7"
                                }
                            }

                            Item { Layout.fillWidth: true }

                            C.Button {
                                implicitHeight: 34
                                text: qsTr("↻  Refresh PSN")
                                onClicked: Chiaki.refreshPsnToken()
                            }
                        }

                        // Highlighted selected LAN console with PSN match
                        Rectangle {
                            Layout.fillWidth: true
                            visible: !dialog.manualIpMode && dialog.selectedDuid.length > 0
                            implicitHeight: matchedRow.implicitHeight + 22
                            radius: 13
                            color: "#160EA5E9"
                            border.width: 1.5
                            border.color: "#6638BDF8"

                            RowLayout {
                                id: matchedRow
                                anchors {
                                    fill: parent
                                    margins: 12
                                }
                                spacing: 12

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Label {
                                        text: qsTr("Matched Selected LAN Console: %1").arg(dialog.selectedName)
                                        font.pixelSize: 14
                                        font.bold: true
                                        color: "#F0F9FF"
                                        elide: Text.ElideRight
                                    }

                                    Label {
                                        text: qsTr("Ready for 1-click automatic PSN pairing without entering a PIN")
                                        font.pixelSize: 12
                                        color: "#7DD3FC"
                                        wrapMode: Text.WordWrap
                                    }
                                }

                                C.Button {
                                    primary: true
                                    implicitHeight: 40
                                    text: qsTr("Auto-Pair %1 via PSN").arg(dialog.selectedName || (dialog.selectedPs5 ? "PS5" : "PS4"))
                                    onClicked: Chiaki.autoRegisterConsole(dialog.selectedDuid, dialog.selectedPs5, dialog.selectedName)
                                }
                            }
                        }

                        // All PSN devices linked to account
                        Repeater {
                            model: Chiaki.psnAvailableHosts

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 62
                                radius: 12
                                color: "#0B1120"
                                border.width: 1
                                border.color: "#1CFFFFFF"

                                RowLayout {
                                    anchors {
                                        fill: parent
                                        leftMargin: 14
                                        rightMargin: 14
                                    }
                                    spacing: 12

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2

                                        Label {
                                            Layout.fillWidth: true
                                            text: modelData.name
                                            font.pixelSize: 14
                                            font.bold: true
                                            color: "#F8FAFC"
                                            elide: Text.ElideRight
                                        }

                                        Label {
                                            Layout.fillWidth: true
                                            text: (modelData.ps5 ? "PlayStation 5" : "PlayStation 4")
                                                + (modelData.discoveredOnLan
                                                    ? ("  ·  " + (Chiaki.settings.streamerMode ? "LAN" : modelData.address))
                                                    : ("  ·  " + qsTr("PSN Cloud")))
                                            font.pixelSize: 12
                                            color: "#8899B5"
                                            elide: Text.ElideRight
                                        }
                                    }

                                    C.Button {
                                        primary: !modelData.registered
                                        implicitHeight: 36
                                        text: modelData.registered ? qsTr("Re-Pair via PSN") : qsTr("Auto-Pair")
                                        onClicked: Chiaki.autoRegisterConsole(modelData.duid, modelData.ps5, modelData.name)
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            visible: Chiaki.psnAvailableHosts.length === 0 && dialog.selectedDuid.length === 0
                            implicitHeight: noPsnDevLbl.implicitHeight + 18
                            radius: 11
                            color: "#09FFFFFF"
                            border.width: 1
                            border.color: "#12FFFFFF"

                            Label {
                                id: noPsnDevLbl
                                anchors {
                                    fill: parent
                                    margins: 10
                                }
                                text: qsTr("No Remote Play-enabled PS5 was returned by PSN yet. Ensure Remote Play is enabled on your PS5 under Settings → System → Remote Play, click Refresh PSN, or switch to the Remote Play PIN tab.")
                                font.pixelSize: 12
                                color: "#8899B5"
                                wrapMode: Text.WordWrap
                            }
                        }
                    }
                }
            }
        }
    }
    }
}
