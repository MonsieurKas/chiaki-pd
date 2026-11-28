import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material

Slider {
    id: control
    property bool firstInFocusChain: false
    property bool lastInFocusChain: false
    property bool sendOutput: false

    implicitWidth: 200
    implicitHeight: 32

    background: Rectangle {
        x: control.leftPadding
        y: control.topPadding + control.availableHeight / 2 - height / 2
        implicitWidth: 200
        implicitHeight: 6
        width: control.availableWidth
        height: implicitHeight
        radius: 3
        color: "#161E31"
        border.width: 1
        border.color: "#18FFFFFF"

        Rectangle {
            width: control.visualPosition * parent.width
            height: parent.height
            radius: 3
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "#0070F3" }
                GradientStop { position: 1.0; color: "#38BDF8" }
            }
        }
    }

    handle: Item {
        x: control.leftPadding + control.visualPosition * (control.availableWidth - width)
        y: control.topPadding + control.availableHeight / 2 - height / 2
        width: 20
        height: 20

        Rectangle {
            anchors.fill: parent
            anchors.margins: -4
            radius: 14
            color: "#3838BDF8"
            opacity: (control.pressed || control.visualFocus || control.hovered) ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }

        Rectangle {
            anchors.fill: parent
            radius: 10
            color: control.pressed ? "#E0F2FE" : "#FFFFFF"
            border.width: 2
            border.color: control.visualFocus || control.pressed ? "#38BDF8" : "#0EA5E9"
        }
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
        }
    }
}
