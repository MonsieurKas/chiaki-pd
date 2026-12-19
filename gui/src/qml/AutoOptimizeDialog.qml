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
    property bool testing: false
    property string testStatus: ""
    property int testPercent: 0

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
        if (!testing)
            autoDoneBtn.forceActiveFocus(Qt.TabFocusReason);
        else
            autoCancelBtn.forceActiveFocus(Qt.TabFocusReason);
    }

    function close() {
        if (!isOpen)
            return;
        if (testing) {
            Chiaki.cancelAutoOptimize();
            testing = false;
        }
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
            onClicked: {
                if (!autoOptimizeDialog.testing)
                    autoOptimizeDialog.close();
            }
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
                    text: autoOptimizeDialog.testing
                          ? qsTr("✦ MEASURING THIS PC AND LINK")
                          : qsTr("✦ HARDWARE & NETWORK AUTO-TUNE")
                    font.pixelSize: 10
                    font.bold: true
                    font.letterSpacing: 1.2
                    color: "#7DD3FC"
                }
            }

            Label {
                Layout.alignment: Qt.AlignHCenter
                text: autoOptimizeDialog.testing
                      ? qsTr("Running Capability Tests")
                      : qsTr("Measured Profile Applied")
                font.pixelSize: 21
                font.bold: true
                color: "#F8FAFC"
            }

            ColumnLayout {
                visible: autoOptimizeDialog.testing
                Layout.fillWidth: true
                spacing: 10

                Label {
                    Layout.fillWidth: true
                    text: autoOptimizeDialog.testStatus || qsTr("Testing decoder, GPU, CPU, and network")
                    font.pixelSize: 13
                    color: "#CBD5E1"
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 10
                    radius: 5
                    color: "#14FFFFFF"

                    Rectangle {
                        width: Math.max(8, parent.width * Math.min(1, autoOptimizeDialog.testPercent / 100))
                        height: parent.height
                        radius: 5
                        color: "#38BDF8"
                    }
                }

                Label {
                    Layout.alignment: Qt.AlignHCenter
                    text: qsTr("%1%").arg(autoOptimizeDialog.testPercent)
                    font.pixelSize: 11
                    font.bold: true
                    color: "#7DD3FC"
                }

                Label {
                    Layout.fillWidth: true
                    text: qsTr("Auto opens each hardware decoder, times GPU 1080p→1440p scaling, checks RTX VSR, measures CPU conversion, and pings the active path before applying settings.")
                    font.pixelSize: 12
                    color: "#94A3B8"
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                }
            }

            GridLayout {
                visible: !autoOptimizeDialog.testing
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
                        implicitHeight: 64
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
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }

            Rectangle {
                visible: !autoOptimizeDialog.testing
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
                        text: qsTr("Decoders:  %1").arg((autoOptimizeDialog.optimizeResult && autoOptimizeDialog.optimizeResult.decoderTestText) || "")
                        font.pixelSize: 12
                        color: "#CBD5E1"
                        wrapMode: Text.WordWrap
                    }
                    Label {
                        Layout.fillWidth: true
                        text: qsTr("GPU test:  %1").arg((autoOptimizeDialog.optimizeResult && autoOptimizeDialog.optimizeResult.gpuTestText) || "")
                        font.pixelSize: 12
                        color: "#CBD5E1"
                        wrapMode: Text.WordWrap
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
                visible: !autoOptimizeDialog.testing && Boolean(autoOptimizeDialog.optimizeResult && autoOptimizeDialog.optimizeResult.restartRecommended)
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
                    id: autoCancelBtn
                    visible: autoOptimizeDialog.testing
                    Layout.preferredWidth: 148
                    Layout.preferredHeight: 40
                    text: qsTr("Cancel")
                    onClicked: autoOptimizeDialog.close()
                }

                C.Button {
                    visible: !autoOptimizeDialog.testing && Boolean(autoOptimizeDialog.optimizeResult && autoOptimizeDialog.optimizeResult.restartRecommended)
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
                    visible: !autoOptimizeDialog.testing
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
