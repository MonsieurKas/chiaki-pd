import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material

import org.streetpea.chiaking

import "controls" as C

DialogView {
    property var consoleIndex
    title: qsTr("Console PIN")
    buttonText: qsTr("Save PIN")
    buttonEnabled: pin.acceptableInput
    onAccepted: {
        Chiaki.setConsolePin(consoleIndex, pin.text.trim());
        stack.pop();
    }

    Item {
        ColumnLayout {
            anchors {
                top: parent.top
                horizontalCenter: parent.horizontalCenter
                topMargin: 36
            }
            width: Math.min(parent.width - 64, 580)

            C.SettingsCard {
                title: qsTr("Remote Play Console PIN")
                subtitle: qsTr("Enter the 4-digit passcode configured on your PlayStation user profile")
                accentBorder: true

                C.SettingsRow {
                    showDivider: false
                    title: qsTr("4-Digit PIN")
                    description: qsTr("Used to unlock your console automatically when connecting")

                    C.TextField {
                        id: pin
                        placeholderText: "••••"
                        validator: RegularExpressionValidator { regularExpression: /[0-9]{4}/ }
                        echoMode: Chiaki.settings.streamerMode ? TextInput.Password : TextInput.Normal
                        Layout.preferredWidth: 180
                        firstInFocusChain: true
                        lastInFocusChain: true
                    }
                }
            }
        }
    }
}
