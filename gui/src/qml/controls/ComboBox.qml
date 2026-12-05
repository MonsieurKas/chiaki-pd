import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material

ComboBox {
    id: control
    property bool firstInFocusChain: false
    property bool lastInFocusChain: false
    implicitContentWidthPolicy: ComboBox.WidestText
    implicitHeight: 40
    font.pixelSize: 14

    background: Item {
        implicitWidth: 210
        implicitHeight: 40

        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            radius: 14
            color: "#2A38BDF8"
            opacity: (control.visualFocus || control.popup.visible) ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 140 } }
        }

        Rectangle {
            anchors.fill: parent
            radius: 11
            color: !control.enabled ? "#090D16" : (control.pressed || control.popup.visible ? "#162138" : (control.hovered ? "#131B2E" : "#0D121F"))
            border.width: control.visualFocus || control.popup.visible ? 1.5 : 1
            border.color: !control.enabled ? "#10FFFFFF" : (control.visualFocus || control.popup.visible ? "#38BDF8" : (control.hovered ? "#30FFFFFF" : "#1AFFFFFF"))

            Rectangle {
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    topMargin: 1
                    leftMargin: 10
                    rightMargin: 10
                }
                height: 1
                color: "#14FFFFFF"
            }
        }
    }

    contentItem: Text {
        leftPadding: 14
        rightPadding: 34
        text: control.displayText
        font: control.font
        color: control.enabled ? "#F8FAFC" : "#475569"
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    indicator: Text {
        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        text: "▾"
        font.pixelSize: 13
        color: control.enabled ? (control.popup.visible ? "#38BDF8" : "#94A3B8") : "#475569"
        rotation: control.popup.visible ? 180 : 0
        Behavior on rotation { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
    }

    delegate: ItemDelegate {
        id: comboDelegate
        width: ListView.view ? ListView.view.width : control.width
        height: 38
        highlighted: control.highlightedIndex === index

        contentItem: Text {
            leftPadding: 12
            rightPadding: 12
            text: {
                if (!control.textRole)
                    return modelData !== undefined ? String(modelData) : "";
                if (modelData && typeof modelData === "object" && modelData[control.textRole] !== undefined)
                    return String(modelData[control.textRole]);
                if (typeof model !== "undefined" && model && model[control.textRole] !== undefined)
                    return String(model[control.textRole]);
                return modelData !== undefined ? String(modelData) : "";
            }
            color: comboDelegate.highlighted ? "#FFFFFF" : (control.currentIndex === index ? "#38BDF8" : "#CBD5E1")
            font.pixelSize: 14
            font.weight: control.currentIndex === index ? Font.DemiBold : Font.Normal
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
        }

        background: Rectangle {
            anchors.fill: parent
            anchors.leftMargin: 4
            anchors.rightMargin: 4
            radius: 8
            color: comboDelegate.highlighted ? "#1E3A5F" : (comboDelegate.hovered ? "#162238" : "transparent")
        }
    }

    popup: Popup {
        y: control.height + 4
        width: control.width
        implicitHeight: Math.min(contentItem.implicitHeight + topPadding + bottomPadding, 320)
        margins: 12
        padding: 4
        modal: true
        dim: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        Overlay.modal: Rectangle {
            color: "transparent"

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onPressed: (mouse) => {
                    control.popup.close();
                    mouse.accepted = true;
                }
            }
        }

        contentItem: ListView {
            clip: true
            implicitHeight: contentHeight
            model: control.popup.visible ? control.delegateModel : null
            currentIndex: control.highlightedIndex
            highlightMoveDuration: 0
            boundsBehavior: Flickable.StopAtBounds

            ScrollIndicator.vertical: ScrollIndicator { }
        }

        background: Rectangle {
            radius: 12
            color: "#F20C111E"
            border.width: 1
            border.color: "#28FFFFFF"
        }
    }

    Keys.onPressed: (event) => {
        switch (event.key) {
        case Qt.Key_Up:
            if (!popup.visible) {
                let item = nextItemInFocusChain(false);
                if (!firstInFocusChain && item)
                    item.forceActiveFocus(Qt.TabFocusReason);
                event.accepted = true;
            }
            break;
        case Qt.Key_Down:
            if (!popup.visible) {
                let item = nextItemInFocusChain();
                if (!lastInFocusChain && item)
                    item.forceActiveFocus(Qt.TabFocusReason);
                event.accepted = true;
            }
            break;
        case Qt.Key_Return:
            if (popup.visible) {
                activated(highlightedIndex);
                popup.close();
            } else {
                popup.open();
            }
            event.accepted = true;
            break;
        }
    }

    Keys.onReleased: (event) => {
        if (event.key == Qt.Key_Return)
            event.accepted = true;
    }
}
