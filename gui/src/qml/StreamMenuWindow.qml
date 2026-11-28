import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Window

import org.streetpea.chiaking

Window {
    id: streamMenuWindow

    property bool open: false
    property bool closing: false

    signal closeRequested()
    signal displaySettingsRequested()
    signal placeboSettingsRequested()
    signal mainViewRequested()
    signal closeAnimationFinished()

    visible: open || closing
    flags: Qt.Tool | Qt.FramelessWindowHint
    color: "transparent"
    modality: Qt.NonModal

    function focusInitialItem() {
        requestActivate();
        closeButton.forceActiveFocus(Qt.TabFocusReason);
    }

    onVisibleChanged: {
        if (visible)
            focusTimer.restart();
    }

    onActiveChanged: {
        if (active && visible)
            focusTimer.restart();
    }

    Shortcut {
        sequences: [StandardKey.Cancel]
        onActivated: streamMenuWindow.closeRequested()
    }

    Shortcut {
        sequence: "Ctrl+O"
        onActivated: {
            if (streamMenuWindow.open)
                streamMenuWindow.closeRequested();
        }
    }

    Behavior on y {
        NumberAnimation {
            id: menuAnimation
            duration: 240
            easing.type: Easing.OutCubic
            onRunningChanged: {
                if (!running && !streamMenuWindow.open)
                    streamMenuWindow.closeAnimationFinished();
            }
        }
    }

    Timer {
        id: focusTimer
        interval: 0
        repeat: false
        onTriggered: {
            if (streamMenuWindow.visible)
                streamMenuWindow.focusInitialItem();
        }
    }

    FocusScope {
        anchors.fill: parent
        focus: true
        Keys.onMenuPressed: streamMenuWindow.closeRequested()
        Keys.onEscapePressed: streamMenuWindow.closeRequested()

        component DockPill: ToolButton {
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
                topMargin: 12
                bottomMargin: 18
            }
            radius: 22
            color: "#F0080C16"
            border.width: 1
            border.color: "#28FFFFFF"

            // Top specular highlight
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

                DockPill {
                    id: closeButton
                    danger: true
                    text: "×  " + qsTr("End")
                    down: activeFocus
                    activeFocusOnTab: true
                    onClicked: {
                        if (Chiaki.session)
                            Chiaki.window.close();
                        else
                            streamMenuWindow.mainViewRequested();
                    }
                    KeyNavigation.right: volumeSlider
                    Keys.onReturnPressed: clicked()
                    Keys.onEscapePressed: streamMenuWindow.closeRequested()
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
                        Keys.onEscapePressed: streamMenuWindow.closeRequested()
                    }

                    Label {
                        Layout.alignment: Qt.AlignHCenter
                        font.pixelSize: 11
                        font.bold: true
                        color: "#94A3B8"
                        text: ((volumeSlider.value / 128.0) * 100).toFixed(0) + "%"
                    }
                }

                DockPill {
                    id: muteButton
                    text: qsTr("Mic")
                    checkable: true
                    enabled: Chiaki.session && Chiaki.session.connected
                    checked: Chiaki.session && !Chiaki.session.muted
                    onToggled: Chiaki.session.muted = !Chiaki.session.muted
                    KeyNavigation.left: volumeSlider
                    KeyNavigation.right: zoomButton
                    Keys.onReturnPressed: toggled()
                    Keys.onEscapePressed: streamMenuWindow.closeRequested()
                }

                DockPill {
                    id: zoomButton
                    text: qsTr("Zoom")
                    checkable: true
                    checked: Chiaki.window.videoMode == ChiakiWindow.VideoMode.Zoom
                    onToggled: Chiaki.window.videoMode = Chiaki.window.videoMode == ChiakiWindow.VideoMode.Zoom ? ChiakiWindow.VideoMode.Normal : ChiakiWindow.VideoMode.Zoom
                    KeyNavigation.left: muteButton
                    KeyNavigation.right: Chiaki.window.videoMode == ChiakiWindow.VideoMode.Zoom ? zoomFactor : stretchButton
                    Keys.onReturnPressed: toggled()
                    Keys.onEscapePressed: streamMenuWindow.closeRequested()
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
                            if (zoomFactor.value === -1)
                                return qsTr("Auto");
                            if (zoomFactor.value >= 0)
                                return (zoomFactor.value + 1).toFixed(2) + "x";
                            return zoomFactor.value.toFixed(2) + "x";
                        }
                    }
                }

                DockPill {
                    id: stretchButton
                    text: qsTr("Stretch")
                    checkable: true
                    checked: Chiaki.window.videoMode == ChiakiWindow.VideoMode.Stretch
                    onToggled: Chiaki.window.videoMode = Chiaki.window.videoMode == ChiakiWindow.VideoMode.Stretch ? ChiakiWindow.VideoMode.Normal : ChiakiWindow.VideoMode.Stretch
                    KeyNavigation.left: Chiaki.window.videoMode == ChiakiWindow.VideoMode.Zoom ? zoomFactor : zoomButton
                    KeyNavigation.right: defaultButton
                    Keys.onReturnPressed: toggled()
                    Keys.onEscapePressed: streamMenuWindow.closeRequested()
                }

                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 36
                    color: "#1AFFFFFF"
                }

                DockPill {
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
                    Keys.onEscapePressed: streamMenuWindow.closeRequested()
                }

                DockPill {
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
                    Keys.onEscapePressed: streamMenuWindow.closeRequested()
                }

                DockPill {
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
                    Keys.onEscapePressed: streamMenuWindow.closeRequested()
                }

                DockPill {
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
                    Keys.onEscapePressed: streamMenuWindow.closeRequested()
                }

                DockPill {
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
                    Keys.onEscapePressed: streamMenuWindow.closeRequested()
                }

                DockPill {
                    id: displaySettingsButton
                    text: qsTr("Display")
                    checkable: false
                    icon.source: "qrc:/icons/settings-20px.svg"
                    onClicked: streamMenuWindow.displaySettingsRequested()
                    KeyNavigation.left: customButton
                    KeyNavigation.right: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.Custom ? placeboSettingsButton : displaySettingsButton
                    Keys.onReturnPressed: clicked()
                    Keys.onEscapePressed: streamMenuWindow.closeRequested()
                }

                DockPill {
                    id: placeboSettingsButton
                    text: qsTr("Renderer")
                    icon.source: "qrc:/icons/settings-20px.svg"
                    checkable: false
                    visible: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.Custom
                    onClicked: streamMenuWindow.placeboSettingsRequested()
                    KeyNavigation.left: displaySettingsButton
                    Keys.onReturnPressed: clicked()
                    Keys.onEscapePressed: streamMenuWindow.closeRequested()
                }

                Item { Layout.fillWidth: true }

                // Live Telemetry Card on Right
                Rectangle {
                    visible: Boolean(Chiaki.session)
                    radius: 14
                    color: "#0CFFFFFF"
                    border.width: 1
                    border.color: "#18FFFFFF"
                    Layout.preferredHeight: 92
                    Layout.preferredWidth: Math.max(210, statsCol.implicitWidth + 30)

                    ColumnLayout {
                        id: statsCol
                        anchors.centerIn: parent
                        spacing: 4

                        RowLayout {
                            Layout.alignment: Qt.AlignRight
                            spacing: 6

                            Label {
                                text: (streamMenuWindow.visible && Chiaki.session) ? Chiaki.session.measuredBitrate.toFixed(1) : "0.0"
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
                                if (!streamMenuWindow.visible || !Chiaki.session) return "";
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
                                text: streamMenuWindow.visible ? qsTr("Loss: %1%").arg((((Chiaki.session && isFinite(Chiaki.session.averagePacketLoss)) ? Chiaki.session.averagePacketLoss : 0) * 100).toFixed(1)) : ""
                            }

                            Label {
                                visible: streamMenuWindow.visible && Chiaki.window.droppedFrames > 0
                                font.pixelSize: 12
                                font.bold: true
                                color: "#FDA4AF"
                                text: streamMenuWindow.visible ? qsTr("Drops: %1").arg(Chiaki.window.droppedFrames) : ""
                            }
                        }
                    }
                }
            }
        }
    }
}
