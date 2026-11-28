import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material

TextField {
    id: control
    property bool firstInFocusChain: false
    property bool lastInFocusChain: false
    property bool sendOutput: false
    readOnly: true
    implicitHeight: 40
    font.pixelSize: 14
    color: "#F8FAFC"
    placeholderTextColor: "#475569"
    selectionColor: "#4438BDF8"
    selectedTextColor: "#FFFFFF"
    leftPadding: 14
    rightPadding: 14

    background: Item {
        implicitWidth: 200
        implicitHeight: 40

        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            radius: 14
            color: "#2838BDF8"
            opacity: (!control.readOnly || control.activeFocus) ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 140 } }
        }

        Rectangle {
            anchors.fill: parent
            radius: 11
            color: !control.readOnly ? "#0B1120" : "#080C15"
            border.width: !control.readOnly || control.activeFocus ? 1.5 : 1
            border.color: !control.readOnly ? "#38BDF8" : (control.activeFocus ? "#7DD3FC" : (control.hovered ? "#2EFFFFFF" : "#1AFFFFFF"))
        }
    }

    onActiveFocusChanged: {
        if (!activeFocus)
            readOnly = true;
    }

    Keys.onPressed: (event) => {
        switch (event.key) {
        case Qt.Key_Up:
            if (!firstInFocusChain && readOnly) {
                let item = nextItemInFocusChain(false);
                if (item)
                    item.forceActiveFocus(Qt.TabFocusReason);
                if(!sendOutput)
                    event.accepted = true;
            }
            break;
        case Qt.Key_Down:
            if (!lastInFocusChain && readOnly) {
                let item = nextItemInFocusChain();
                if (item)
                    item.forceActiveFocus(Qt.TabFocusReason);
                if(!sendOutput)
                    event.accepted = true;
            }
            break;
        case Qt.Key_Return:
            if (readOnly) {
                readOnly = false;
                Qt.inputMethod.show();
                event.accepted = true;
            } else {
                readOnly = true;
            }
            break;
        case Qt.Key_Escape:
            if (!readOnly) {
                readOnly = true;
                editingFinished();
                event.accepted = true;
            }
            break;
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: parent.readOnly
        onClicked: {
            parent.forceActiveFocus(Qt.TabFocusReason);
            parent.readOnly = false;
            Qt.inputMethod.show();
        }
    }
}
