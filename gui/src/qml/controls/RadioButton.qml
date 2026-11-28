import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material

RadioButton {
    id: control
    property bool firstInFocusChain: false
    property bool lastInFocusChain: false

    implicitHeight: 34
    font.pixelSize: 14

    indicator: Rectangle {
        implicitWidth: 20
        implicitHeight: 20
        x: control.leftPadding
        y: parent.height / 2 - height / 2
        radius: 10
        color: control.checked ? "#132944" : "#0D121F"
        border.width: control.visualFocus ? 2 : 1.5
        border.color: control.visualFocus ? "#7DD3FC" : (control.checked ? "#38BDF8" : "#2E3B56")

        Rectangle {
            width: 10
            height: 10
            anchors.centerIn: parent
            radius: 5
            color: "#38BDF8"
            scale: control.checked ? 1.0 : 0.0
            Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutBack } }
        }
    }

    contentItem: Text {
        text: control.text
        font: control.font
        color: control.enabled ? (control.checked ? "#F8FAFC" : "#CBD5E1") : "#475569"
        verticalAlignment: Text.AlignVCenter
        leftPadding: control.indicator.width + control.spacing
    }

    Keys.onPressed: (event) => {
        switch (event.key) {
        case Qt.Key_Up:
            if (!firstInFocusChain) {
                let item = nextItemInFocusChain(false);
                if (item)
                    item.forceActiveFocus(Qt.TabFocusReason);
                event.accepted = true;
            }
            break;
        case Qt.Key_Down:
            if (!lastInFocusChain) {
                let item = nextItemInFocusChain();
                if (item)
                    item.forceActiveFocus(Qt.TabFocusReason);
                event.accepted = true;
            }
            break;
        case Qt.Key_Return:
            if (visualFocus) {
                toggle();
                toggled();
            }
            event.accepted = true;
            break;
        }
    }
}
