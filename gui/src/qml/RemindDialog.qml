import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material
import "controls" as C

import org.streetpea.chiaking

Dialog {
    id: dialog
    property alias text: label.text
    property var remotePlay
    property var callback
    property bool newDialogOpen: false
    property Item restoreFocusItem
    parent: Overlay.overlay
    x: Math.round((root.width - width) / 2)
    y: Math.round((root.height - height) / 2)
    modal: true
    padding: 28
    topPadding: 24
    bottomPadding: 26

    background: Rectangle {
        radius: 20
        color: "#F20B101D"
        border.width: 1
        border.color: "#28FFFFFF"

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
            color: "#38FFFFFF"
        }
    }

    header: Label {
        text: dialog.title
        font.pixelSize: 20
        font.bold: true
        color: "#F8FAFC"
        horizontalAlignment: Text.AlignHCenter
        topPadding: 24
        bottomPadding: 4
        leftPadding: 28
        rightPadding: 28
    }

    onOpened: label.forceActiveFocus(Qt.TabFocusReason)
    onAccepted: {
        newDialogOpen = true;
        restoreFocus();
        callback();
    }
    onRejected: {
        if(dialog.remotePlay)
            Chiaki.settings.remotePlayAsk = false;
        else
            Chiaki.settings.addSteamShortcutAsk = false;
    }
    onClosed: {
        if(newDialogOpen)
            return;
        restoreFocus();
        if(!remotePlay && Chiaki.settings.remotePlayAsk)
        {
            if(!Chiaki.settings.psnRefreshToken || !Chiaki.settings.psnAuthToken || !Chiaki.settings.psnAuthTokenExpiry || !Chiaki.settings.psnAccountId)
                root.showRemindDialog(qsTr("Remote Play via PSN"), qsTr("Would you like to connect to PSN?\nThis enables:\n- Automatic registration\n- Playing outside of your home network without port forwarding?") + "\n\n" + qsTr("(Note: If you select no now and want to do this later, go to the Config section of the settings.)"), true, () => root.showPSNTokenDialog(false));
            else
                Chiaki.settings.remotePlayAsk = false;
        }
    }

    function restoreFocus() {
        if (restoreFocusItem)
            restoreFocusItem.forceActiveFocus(Qt.TabFocusReason);
        label.focus = false;
    }

    ColumnLayout {
        spacing: 22

        Label {
            id: label
            Layout.alignment: Qt.AlignHCenter
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: 15
            color: "#CBD5E1"
            wrapMode: Text.WordWrap
            Keys.onEscapePressed: dialog.reject()
            Keys.onReturnPressed: dialog.accept()
            Keys.onYesPressed: dialog.close()
        }

        RowLayout {
            Layout.alignment: Qt.AlignCenter
            spacing: 14

            C.Button {
                primary: true
                text: qsTr("Yes")
                leftPadding: 46
                rightPadding: 22
                implicitHeight: 42
                onClicked: dialog.accept()

                Image {
                    anchors {
                        left: parent.left
                        verticalCenter: parent.verticalCenter
                        leftMargin: 12
                    }
                    width: 22
                    height: 22
                    sourceSize: Qt.size(width, height)
                    source: root.controllerButton("cross")
                }
            }

            C.Button {
                text: qsTr("No")
                leftPadding: 46
                rightPadding: 22
                implicitHeight: 42
                onClicked: dialog.reject()

                Image {
                    anchors {
                        left: parent.left
                        verticalCenter: parent.verticalCenter
                        leftMargin: 12
                    }
                    width: 22
                    height: 22
                    sourceSize: Qt.size(width, height)
                    source: root.controllerButton("moon")
                }
            }

            C.Button {
                text: qsTr("Remind Me Later")
                leftPadding: 46
                rightPadding: 22
                implicitHeight: 42
                onClicked: dialog.close()

                Image {
                    anchors {
                        left: parent.left
                        verticalCenter: parent.verticalCenter
                        leftMargin: 12
                    }
                    width: 22
                    height: 22
                    sourceSize: Qt.size(width, height)
                    source: root.controllerButton("pyramid")
                }
            }
        }
    }
}
