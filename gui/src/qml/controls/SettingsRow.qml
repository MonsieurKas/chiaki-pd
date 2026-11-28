import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

ColumnLayout {
    id: rowRoot
    property string title: ""
    property string description: ""
    property bool showDivider: true
    default property alias controlData: controlSlot.data

    Layout.fillWidth: true
    spacing: 0

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: "#12FFFFFF"
        visible: rowRoot.showDivider
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: rowRoot.showDivider ? 14 : 4
        Layout.bottomMargin: 14
        spacing: 20

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 3

            Label {
                Layout.fillWidth: true
                text: rowRoot.title
                font.pixelSize: 15
                font.weight: Font.Medium
                color: "#F1F5F9"
                wrapMode: Text.WordWrap
            }

            Label {
                Layout.fillWidth: true
                text: rowRoot.description
                font.pixelSize: 13
                color: "#7C8BA6"
                wrapMode: Text.WordWrap
                visible: rowRoot.description.length > 0
            }
        }

        RowLayout {
            id: controlSlot
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            spacing: 12
        }
    }
}
