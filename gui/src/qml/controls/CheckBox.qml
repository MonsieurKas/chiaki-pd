import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material

CheckBox {
    id: control
    property bool firstInFocusChain: false
    property bool lastInFocusChain: false
    property bool sendOutput: false

    implicitHeight: Math.max(30, contentItem.implicitHeight)
    spacing: text.length > 0 ? 12 : 0

    indicator: Item {
        x: control.leftPadding
        y: (control.height - height) / 2
        width: 48
        height: 26

        // Ambient glow when active or focused
        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            radius: 16
            color: control.checked ? "#2E38BDF8" : "#22FFFFFF"
            opacity: (control.visualFocus || (control.checked && control.hovered)) ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 140 } }
        }

        Rectangle {
            anchors.fill: parent
            radius: 13
            color: !control.enabled ? "#0E1320" : (control.checked ? "#0088FF" : "#141B2D")
            border.width: control.visualFocus ? 2 : 1
            border.color: control.visualFocus ? "#7DD3FC" : (control.checked ? "#38BDF8" : (control.hovered ? "#33FFFFFF" : "#1CFFFFFF"))

            Behavior on color {
                ColorAnimation { duration: 150 }
            }
            Behavior on border.color {
                ColorAnimation { duration: 150 }
            }

            Rectangle {
                width: 20
                height: 20
                radius: 10
                y: 3
                x: control.checked ? parent.width - width - 3 : 3
                color: control.enabled ? "#FFFFFF" : "#475569"

                Behavior on x {
                    NumberAnimation { duration: 160; easing.type: Easing.OutBack; easing.overshoot: 1.1 }
                }
            }
        }
    }

    contentItem: Text {
        text: control.text
        font.pixelSize: 14
        color: control.enabled ? "#E2E8F0" : "#475569"
        verticalAlignment: Text.AlignVCenter
        leftPadding: control.indicator.width + (control.text.length > 0 ? control.spacing : 0)
        visible: control.text.length > 0
    }

    Keys.onPressed: (event) => {
        switch (event.key) {
        case Qt.Key_Up:
            if (!firstInFocusChain) {
                let item = nextItemInFocusChain(false);
                if (item)
                    item.forceActiveFocus(Qt.TabFocusReason);
                if(!sendOutput)
                    event.accepted = true;
            }
            break;
        case Qt.Key_Down:
            if (!lastInFocusChain) {
                let item = nextItemInFocusChain();
                if (item)
                    item.forceActiveFocus(Qt.TabFocusReason);
                if(!sendOutput)
                    event.accepted = true;
            }
            break;
        case Qt.Key_Return:
            if (visualFocus) {
                toggle();
                clicked();
            }
            event.accepted = true;
            break;
        }
    }
}
