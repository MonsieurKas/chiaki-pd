import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Rectangle {
    id: card
    property string title: ""
    property string subtitle: ""
    property string badgeText: ""
    property bool collapsible: false
    property bool expanded: true
    property bool accentBorder: false
    default property alias contentData: bodyColumn.data

    Layout.fillWidth: true
    implicitHeight: mainColumn.implicitHeight + 40
    radius: 16
    color: "#E00D121F"
    border.width: 1
    border.color: accentBorder ? "#4438BDF8" : "#16FFFFFF"

    // Subtle specular glass highlight on top rim
    Rectangle {
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            topMargin: 1
            leftMargin: 18
            rightMargin: 18
        }
        height: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.35; color: card.accentBorder ? "#5538BDF8" : "#24FFFFFF" }
            GradientStop { position: 0.65; color: card.accentBorder ? "#5538BDF8" : "#24FFFFFF" }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    ColumnLayout {
        id: mainColumn
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            topMargin: 20
            bottomMargin: 20
            leftMargin: 24
            rightMargin: 24
        }
        spacing: 14

        Item {
            Layout.fillWidth: true
            implicitHeight: headerRow.implicitHeight
            visible: card.title.length > 0 || card.subtitle.length > 0 || card.collapsible

            RowLayout {
                id: headerRow
                anchors.fill: parent
                spacing: 12

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3

                    Label {
                        text: card.title
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                        color: "#F8FAFC"
                        visible: card.title.length > 0
                    }

                    Label {
                        Layout.fillWidth: true
                        text: card.subtitle
                        font.pixelSize: 13
                        color: "#7C8BA6"
                        wrapMode: Text.WordWrap
                        visible: card.subtitle.length > 0
                    }
                }

                Rectangle {
                    radius: 10
                    color: card.accentBorder ? "#1F0EA5E9" : "#12FFFFFF"
                    border.width: 1
                    border.color: card.accentBorder ? "#5538BDF8" : "#1EFFFFFF"
                    implicitWidth: badgeLabel.implicitWidth + 20
                    implicitHeight: 26
                    visible: card.badgeText.length > 0

                    Label {
                        id: badgeLabel
                        anchors.centerIn: parent
                        text: card.badgeText
                        font.pixelSize: 11
                        font.bold: true
                        font.letterSpacing: 0.6
                        color: card.accentBorder ? "#7DD3FC" : "#94A3B8"
                    }
                }

                Rectangle {
                    radius: 9
                    color: toggleMouse.containsMouse ? "#1EFFFFFF" : "#0EFFFFFF"
                    border.width: 1
                    border.color: toggleMouse.containsMouse ? "#30FFFFFF" : "#18FFFFFF"
                    implicitWidth: collapseRow.implicitWidth + 18
                    implicitHeight: 28
                    visible: card.collapsible

                    RowLayout {
                        id: collapseRow
                        anchors.centerIn: parent
                        spacing: 6

                        Label {
                            text: card.expanded ? qsTr("Hide") : qsTr("Show")
                            font.pixelSize: 12
                            color: "#CBD5E1"
                        }

                        Label {
                            text: card.expanded ? "▾" : "▸"
                            font.pixelSize: 12
                            color: "#38BDF8"
                        }
                    }
                }
            }

            MouseArea {
                id: toggleMouse
                anchors.fill: parent
                enabled: card.collapsible
                hoverEnabled: card.collapsible
                cursorShape: card.collapsible ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: card.expanded = !card.expanded
            }
        }

        ColumnLayout {
            id: bodyColumn
            Layout.fillWidth: true
            spacing: 0
            visible: card.expanded
        }
    }
}
