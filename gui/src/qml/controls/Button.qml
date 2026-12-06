import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material

Button {
    id: control
    property bool firstInFocusChain: false
    property bool lastInFocusChain: false
    property bool sendOutput: false
    property bool primary: false
    property bool danger: false

    implicitHeight: 40
    topInset: 0
    bottomInset: 0
    topPadding: 0
    bottomPadding: 0
    leftPadding: 18
    rightPadding: 18
    font.pixelSize: 14
    font.weight: (primary || visualFocus) ? Font.DemiBold : Font.Medium

    scale: control.pressed ? 0.98 : 1.0
    Behavior on scale {
        NumberAnimation { duration: 100; easing.type: Easing.OutCubic }
    }

    background: Item {
        implicitWidth: 96
        implicitHeight: 40

        // Soft focus/primary ambient glow
        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            radius: 14
            color: control.danger ? "#33F43F5E" : "#3038BDF8"
            opacity: (control.visualFocus || (control.primary && control.hovered)) ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 150 } }
        }

        Rectangle {
            id: btnSurface
            anchors.fill: parent
            radius: 11
            gradient: Gradient {
                GradientStop {
                    position: 0.0
                    color: {
                        if (!control.enabled) return "#0D111C";
                        if (control.danger) return control.pressed ? "#BE123C" : (control.hovered || control.visualFocus ? "#E11D48" : "#2D121E");
                        if (control.primary || control.visualFocus) return control.pressed ? "#0284C7" : (control.hovered ? "#22B8FF" : "#0EA5E9");
                        return control.pressed ? "#1B253A" : (control.hovered ? "#192338" : "#121826");
                    }
                }
                GradientStop {
                    position: 1.0
                    color: {
                        if (!control.enabled) return "#0A0E17";
                        if (control.danger) return control.pressed ? "#9F1239" : (control.hovered || control.visualFocus ? "#BE123C" : "#210E17");
                        if (control.primary || control.visualFocus) return control.pressed ? "#0369A1" : (control.hovered ? "#0284C7" : "#0070F3");
                        return control.pressed ? "#141C2E" : (control.hovered ? "#131B2C" : "#0D121E");
                    }
                }
            }
            border.width: 1
            border.color: {
                if (!control.enabled) return "#14FFFFFF";
                if (control.danger) return control.hovered || control.visualFocus ? "#FDA4AF" : "#4DF43F5E";
                if (control.primary || control.visualFocus) return "#7DD3FC";
                return control.hovered ? "#38FFFFFF" : "#1CFFFFFF";
            }

            // Crisp top specular glass sheen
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
                color: (control.primary || control.visualFocus) ? "#55FFFFFF" : "#18FFFFFF"
            }
        }
    }

    contentItem: Text {
        text: control.text
        font: control.font
        color: {
            if (!control.enabled) return "#475569";
            if (control.danger && !control.hovered && !control.visualFocus) return "#FDA4AF";
            return "#F8FAFC";
        }
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    Component.onDestruction: {
        if (visualFocus) {
            let item = nextItemInFocusChain();
            if (item)
                item.forceActiveFocus(Qt.TabFocusReason);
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
        case Qt.Key_Return:
            if (visualFocus) {
                clicked();
            }
            event.accepted = true;
            break;
        }
    }
}
