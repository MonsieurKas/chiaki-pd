import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material
import "controls" as C

Dialog {
    id: dialog
    property alias text: label.text
    property var callback
    property var rejectCallback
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
    onClosed: if(!newDialogOpen) { restoreFocus() }

    onRejected: {
        if(rejectCallback)
        {
            newDialogOpen = true;
            restoreFocus();
            rejectCallback();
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
        }
    }
}
