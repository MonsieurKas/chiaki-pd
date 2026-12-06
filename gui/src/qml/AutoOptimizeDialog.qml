import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

import org.chiaki.pd

import "controls" as C

FocusScope {
    id: autoOptimizeDialog

    property var optimizeResult: ({})
    property Item restoreFocusItem: null
    property bool isOpen: false

    anchors.fill: parent
    z: 9999
    visible: opacity > 0
    opacity: isOpen ? 1.0 : 0.0

    Behavior on opacity {
        NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
    }

    Keys.onEscapePressed: (event) => {
        autoOptimizeDialog.close();
        event.accepted = true;
    }

    function open() {
        isOpen = true;
        autoDoneBtn.forceActiveFocus(Qt.TabFocusReason);
    }

    function close() {
        if (!isOpen)
            return;
        isOpen = false;
        if (restoreFocusItem)
            restoreFocusItem.forceActiveFocus(Qt.TabFocusReason);
    }

    Rectangle {
        anchors.fill: parent
        color: "#B8040814"

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.AllButtons
            onClicked: autoOptimizeDialog.close()
            onWheel: (wheel) => { wheel.accepted = true; }
        }
    }

    Rectangle {
        id: modalCard
        anchors.centerIn: parent
        width: Math.min(540, parent.width - 80)
        implicitHeight: contentCol.implicitHeight + 48
        height: implicitHeight
        radius: 24
        color: "#F5090D18"
        border.width: 1
        border.color: "#2CFFFFFF"

        // Prevent clicks/hover/scroll inside the card from passing through to the backdrop
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.AllButtons
            onWheel: (wheel) => { wheel.accepted = true; }
        }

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
                GradientStop { position: 0.5; color: "#5538BDF8" }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        ColumnLayout {
            id: contentCol
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                leftMargin: 26
                rightMargin: 26
                topMargin: 24
                bottomMargin: 24
            }
            spacing: 14

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                radius: 10
                color: "#1F0EA5E9"
                border.width: 1
                border.color: "#5538BDF8"
                implicitWidth: autoBadgeLbl.implicitWidth + 20
                implicitHeight: 24

                Label {
                    id: autoBadgeLbl
                    anchors.centerIn: parent
                    text: qsTr("✦ HARDWARE & NETWORK AUTO-TUNE")
                    font.pixelSize: 10
                    font.bold: true
                    font.letterSpacing: 1.2
                    color: "#7DD3FC"
                }
            }

            Label {
                Layout.alignment: Qt.AlignHCenter
                text: qsTr("Optimal Profile Applied")
                font.pixelSize: 21
                font.bold: true
                color: "#F8FAFC"
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 10
                rowSpacing: 10

                Repeater {
                    model: [
                        { label: qsTr("CPU"), value: (autoOptimizeDialog.optimizeResult && autoOptimizeDialog.optimizeResult.cpuText) || qsTr("Auto") },
                        { label: qsTr("GPU"), value: (autoOptimizeDialog.optimizeResult && autoOptimizeDialog.optimizeResult.gpuText) || qsTr("Auto") },
                        { label: qsTr("DISPLAY"), value: (autoOptimizeDialog.optimizeResult && autoOptimizeDialog.optimizeResult.displayText) || qsTr("Auto") },
                        { label: qsTr("NETWORK"), value: (autoOptimizeDialog.optimizeResult && autoOptimizeDialog.optimizeResult.networkText) || qsTr("Auto") }
                    ]

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 54
                        radius: 12
                        color: "#0CFFFFFF"
                        border.width: 1
                        border.color: "#18FFFFFF"

                        ColumnLayout {
                            anchors {
                                fill: parent
                                leftMargin: 12
                                rightMargin: 12
                                topMargin: 8
                                bottomMargin: 8
                            }
                            spacing: 2

                            Label {
                                text: modelData.label
                                font.pixelSize: 10
                                font.bold: true
                                font.letterSpacing: 0.9
                                color: "#64748B"
                            }
                            Label {
                                Layout.fillWidth: true
                                text: modelData.value
                                font.pixelSize: 12
                                font.bold: true
                                color: "#E2E8F0"
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: appliedProfileCol.implicitHeight + 24
                radius: 14
                color: "#140EA5E9"
                border.width: 1
                border.color: "#3838BDF8"

                ColumnLayout {
                    id: appliedProfileCol
                    anchors {
                        fill: parent
                        margins: 12
                    }
                    spacing: 6

                    Label {
                        text: qsTr("APPLIED CONFIGURATION (%1)").arg((autoOptimizeDialog.optimizeResult && autoOptimizeDialog.optimizeResult.consoleText) || "PS5")
                        font.pixelSize: 10
                        font.bold: true
                        font.letterSpacing: 1.0
                        color: "#7DD3FC"
                    }
                    Label {
                        Layout.fillWidth: true
                        text: qsTr("Stream:  %1").arg((autoOptimizeDialog.optimizeResult && autoOptimizeDialog.optimizeResult.streamProfileText) || "")
                        font.pixelSize: 12
                        color: "#F8FAFC"
                        elide: Text.ElideRight
                    }
                    Label {
                        Layout.fillWidth: true
                        text: qsTr("Upscaler:  %1").arg((autoOptimizeDialog.optimizeResult && autoOptimizeDialog.optimizeResult.upscalerText) || "")
                        font.pixelSize: 12
                        color: "#F8FAFC"
                        elide: Text.ElideRight
                    }
                    Label {
                        Layout.fillWidth: true
                        text: qsTr("Pipeline:  %1").arg((autoOptimizeDialog.optimizeResult && autoOptimizeDialog.optimizeResult.pipelineText) || "")
                        font.pixelSize: 12
                        color: "#CBD5E1"
                        elide: Text.ElideRight
                    }
                    Label {
                        Layout.fillWidth: true
                        text: qsTr("Audio & Window:  %1").arg((autoOptimizeDialog.optimizeResult && autoOptimizeDialog.optimizeResult.audioWindowText) || "")
                        font.pixelSize: 12
                        color: "#CBD5E1"
                        elide: Text.ElideRight
                    }
                }
            }

            Rectangle {
                visible: Boolean(autoOptimizeDialog.optimizeResult && autoOptimizeDialog.optimizeResult.restartRecommended)
                Layout.fillWidth: true
                implicitHeight: restartNoteLbl.implicitHeight + 16
                radius: 10
                color: "#26F59E0B"
                border.width: 1
                border.color: "#55F59E0B"

                Label {
                    id: restartNoteLbl
                    anchors {
                        fill: parent
                        leftMargin: 12
                        rightMargin: 12
                        topMargin: 8
                        bottomMargin: 8
                    }
                    text: qsTr("Restart Chiaki-pd to apply the updated Vulkan / Direct Mapping backend.")
                    font.pixelSize: 12
                    color: "#FCD34D"
                    wrapMode: Text.WordWrap
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 4
                spacing: 12

                C.Button {
                    visible: Boolean(autoOptimizeDialog.optimizeResult && autoOptimizeDialog.optimizeResult.restartRecommended)
                    Layout.preferredWidth: 148
                    Layout.preferredHeight: 40
                    text: qsTr("Restart Now")
                    onClicked: {
                        if (Chiaki.settings.restartApplication())
                            Qt.quit();
                    }
                }

                C.Button {
                    id: autoDoneBtn
                    Layout.preferredWidth: 148
                    Layout.preferredHeight: 40
                    primary: true
                    text: qsTr("Done")
                    onClicked: autoOptimizeDialog.close()
                }
            }
        }
    }
}
