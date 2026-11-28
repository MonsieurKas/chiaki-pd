import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material

import org.streetpea.chiaking

Rectangle {
    id: view
    property bool allowClose: false
    property bool textVisible: false
    color: "#05070C"

    function stop() {
        if (!allowClose)
            return;
        Chiaki.stopAutoConnect();
        root.showMainView();
    }

    function cancel() {
        if(!allowClose)
            return;
        view.textVisible = false;
        infoLabel.text = qsTr("Cancelling connection...");
        failTimer.start();
    }

    Keys.onEscapePressed: view.cancel()

    Shortcut {
        sequence: "Ctrl+Q"
        onActivated: view.cancel()
    }

    MouseArea {
        anchors.fill: parent
        enabled: view.allowClose
        acceptedButtons: Qt.RightButton
        onClicked: view.cancel()
    }

    // Artifact-free GPU-filtered radial volumetric aura
    Image {
        width: Math.min(parent.width, parent.height) * 0.85
        height: width
        anchors.centerIn: parent
        smooth: true
        sourceSize: Qt.size(256, 256)
        source: "data:image/svg+xml;utf8," + encodeURIComponent(
            "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 256 256'>" +
            "<defs><radialGradient id='g' cx='50%' cy='50%' r='50%'>" +
            "<stop offset='0%' stop-color='#0070F3' stop-opacity='0.22'/>" +
            "<stop offset='50%' stop-color='#0EA5E9' stop-opacity='0.06'/>" +
            "<stop offset='100%' stop-color='#0070F3' stop-opacity='0'/>" +
            "</radialGradient></defs><rect width='256' height='256' fill='url(#g)'/></svg>")
    }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: 22

        // DualSense Orbital Loader
        Item {
            id: orbitalLoader
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 84
            Layout.preferredHeight: 84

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
                    duration: 1200
                    loops: Animation.Infinite
                    running: view.visible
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
                color: "#160EA5E9"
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
            id: infoLabel
            Layout.alignment: Qt.AlignHCenter
            opacity: view.allowClose ? 1.0 : 0.75
            text: qsTr("Waking & connecting to PlayStation...")
            font.pixelSize: 20
            font.bold: true
            color: "#F8FAFC"

            Behavior on opacity { NumberAnimation { duration: 250 } }
        }

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            radius: 12
            color: "#0EFFFFFF"
            border.width: 1
            border.color: "#1CFFFFFF"
            implicitWidth: closeMessageLabel.implicitWidth + 28
            implicitHeight: 34
            opacity: textVisible ? 1.0 : 0.0
            visible: opacity > 0

            Behavior on opacity { NumberAnimation { duration: 250 } }

            Label {
                id: closeMessageLabel
                anchors.centerIn: parent
                font.pixelSize: 13
                color: "#94A3B8"
                text: qsTr("Press %1 to cancel connection").arg(Chiaki.controllers.length ? (root.controllerButton("circle").includes("deck") ? "B" : "Circle") : "Escape or Right-Click")
            }
        }
    }

    Timer {
        interval: 1500
        running: true
        onTriggered: {
            view.allowClose = true
            view.textVisible = true
        }
    }

    Timer {
        id: failTimer
        interval: 2000
        running: false
        onTriggered: view.stop();
    }

    Connections {
        target: Chiaki

        function onWakeupStartFailed() {
            view.textVisible = false;
            infoLabel.text = qsTr("Timed out waiting for console. Returning...");
            failTimer.start();
        }
    }
}
