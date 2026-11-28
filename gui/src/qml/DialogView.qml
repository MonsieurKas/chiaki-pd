import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material

Item {
    id: dialog
    property alias header: headerLabel.text
    property alias title: titleLabel.text
    property alias buttonText: okButton.text
    property alias buttonEnabled: okButton.enabled
    property alias buttonVisible: okButton.visible
    property Item restoreFocusItem
    default property Item mainItem: null

    signal accepted()
    signal rejected()

    function close() {
        root.closeDialog();
    }

    Keys.onEscapePressed: close()

    Keys.onMenuPressed: {
        if (okButton.enabled)
            okButton.clicked()
    }

    StackView.onDeactivating: {
        restoreFocusItem = Window.window.activeFocusItem;
    }

    StackView.onActivated: {
        if (!restoreFocusItem) {
            let item = mainItem.nextItemInFocusChain();
            if (item)
                item.forceActiveFocus(Qt.TabFocusReason);
        } else {
            restoreFocusItem.forceActiveFocus(Qt.TabFocusReason);
            restoreFocusItem = null;
        }
    }

    onMainItemChanged: {
        if (mainItem) {
            mainItem.parent = contentItem;
            mainItem.anchors.fill = contentItem;
        }
    }

    // Obsidian spatial backdrop with artifact-free SVG radial top light wash
    Rectangle {
        anchors.fill: parent
        clip: true
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#070A12" }
            GradientStop { position: 0.55; color: "#05070E" }
            GradientStop { position: 1.0; color: "#030509" }
        }

        Image {
            width: Math.max(parent.width * 0.85, 760)
            height: width
            x: parent.width * 0.52 - width * 0.5
            y: 40 - height * 0.5
            smooth: true
            sourceSize: Qt.size(256, 256)
            source: "data:image/svg+xml;utf8," + encodeURIComponent(
                "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 256 256'>" +
                "<defs><radialGradient id='g' cx='50%' cy='50%' r='50%'>" +
                "<stop offset='0%' stop-color='#0070F3' stop-opacity='0.14'/>" +
                "<stop offset='50%' stop-color='#0EA5E9' stop-opacity='0.04'/>" +
                "<stop offset='100%' stop-color='#0070F3' stop-opacity='0'/>" +
                "</radialGradient></defs><rect width='256' height='256' fill='url(#g)'/></svg>")
        }
    }

    ToolBar {
        id: toolBar
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
        }
        height: 64

        background: Rectangle {
            color: "#E8080C16"
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 1
                color: "#16FFFFFF"
            }
        }

        RowLayout {
            anchors {
                fill: parent
                leftMargin: 20
                rightMargin: 20
            }

            Button {
                id: backButton
                Layout.preferredHeight: 38
                Layout.preferredWidth: 96
                flat: true
                text: "❮  " + qsTr("Back")
                focusPolicy: Qt.NoFocus
                onClicked: {
                    dialog.rejected();
                    dialog.close();
                }
                scale: backButton.pressed ? 0.97 : 1.0
                Behavior on scale { NumberAnimation { duration: 90 } }

                background: Rectangle {
                    radius: 11
                    color: backButton.hovered ? "#1AFFFFFF" : "#0EFFFFFF"
                    border.width: 1
                    border.color: backButton.hovered ? "#34FFFFFF" : "#18FFFFFF"
                }
                contentItem: Text {
                    text: backButton.text
                    font.pixelSize: 14
                    font.weight: Font.Medium
                    color: "#E2E8F0"
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }

            Item { Layout.fillWidth: true }

            Button {
                id: okButton
                Layout.preferredHeight: 38
                flat: true
                leftPadding: 16
                rightPadding: 16
                font.pixelSize: 14
                font.weight: Font.DemiBold
                focusPolicy: Qt.NoFocus
                onClicked: dialog.accepted()
                icon.source: "qrc:/icons/options.svg"
                icon.width: 20
                icon.height: 20
                icon.color: "#F8FAFC"
                scale: okButton.pressed ? 0.97 : 1.0
                Behavior on scale { NumberAnimation { duration: 90 } }

                background: Rectangle {
                    radius: 11
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: !okButton.enabled ? "#111624" : (okButton.hovered ? "#22B8FF" : "#0EA5E9") }
                        GradientStop { position: 1.0; color: !okButton.enabled ? "#0D121D" : (okButton.hovered ? "#0284C7" : "#0070F3") }
                    }
                    border.width: 1
                    border.color: okButton.enabled ? "#667DD3FC" : "#14FFFFFF"
                }
            }
        }

        Label {
            id: titleLabel
            anchors.centerIn: parent
            horizontalAlignment: Qt.AlignHCenter
            verticalAlignment: Qt.AlignVCenter
            font.weight: Font.DemiBold
            font.pixelSize: 18
            color: "#F8FAFC"
        }

        Label {
            id: headerLabel
            anchors {
                top: parent.top
                left: titleLabel.right
                right: parent.right
                rightMargin: 24
                verticalCenter: parent.verticalCenter
            }
            horizontalAlignment: Qt.AlignRight
            verticalAlignment: Qt.AlignVCenter
            font.pixelSize: 12
            color: "#64748B"
        }
    }

    Item {
        id: contentItem
        anchors {
            top: toolBar.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
    }
}
