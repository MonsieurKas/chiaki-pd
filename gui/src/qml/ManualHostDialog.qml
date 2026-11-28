import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material

import org.streetpea.chiaking

import "controls" as C

DialogView {
    title: qsTr("Add Manual Console")
    buttonText: qsTr("Add Console")
    buttonEnabled: hostField.text.trim() && (consoleCombo.model[consoleCombo.currentIndex].index != -1)
    onAccepted: {
        Chiaki.addManualHost(consoleCombo.model[consoleCombo.currentIndex].index, hostField.text.trim());
        close();
    }

    Item {
        ColumnLayout {
            anchors {
                top: parent.top
                horizontalCenter: parent.horizontalCenter
                topMargin: 36
            }
            width: Math.min(parent.width - 64, 640)
            spacing: 18

            C.SettingsCard {
                title: qsTr("Manual Console Connection")
                subtitle: qsTr("Enter a console IP address or hostname and pick a registered profile")
                accentBorder: true

                C.SettingsRow {
                    showDivider: false
                    title: qsTr("Host Address")
                    description: qsTr("Local IP address (e.g. 192.168.0.199) or remote hostname")

                    C.TextField {
                        id: hostField
                        placeholderText: "192.168.0.199"
                        echoMode: Chiaki.settings.streamerMode ? TextInput.Password : TextInput.Normal
                        Layout.preferredWidth: 280
                        firstInFocusChain: true
                    }
                }

                C.SettingsRow {
                    title: qsTr("Registered Console")
                    description: qsTr("Link to an existing registration or register on first connect")

                    C.ComboBox {
                        id: consoleCombo
                        Layout.preferredWidth: 280
                        lastInFocusChain: true
                        textRole: "name"
                        model: {
                            let m = [];
                            if(Chiaki.settings.registeredHosts.length > 0)
                            {
                                m.push({
                                    name: qsTr("Select an Option"),
                                    index: -1,
                                });
                            }
                            let i = 0;
                            for (; i < Chiaki.settings.registeredHosts.length; ++i) {
                                let host = Chiaki.settings.registeredHosts[i];
                                m.push({
                                    name: "%1 (%2)".arg(Chiaki.settings.streamerMode ? "hidden" : host.mac).arg(host.name),
                                    index: i,
                                });
                            }
                            m.push({
                                name: qsTr("Register on first Connection"),
                                index: i,
                            });
                            return m;
                        }
                    }
                }
            }
        }
    }
}
