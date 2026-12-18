pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami

KCM.SimpleKCM {
    id: root

    property alias cfg_ctlPath: ctlPathField.text
    property alias cfg_hideWhenDisconnected: hideWhenDisconnectedCheck.checked
    property alias cfg_showBatteryInPanel: showBatteryCheck.checked

    Kirigami.FormLayout {
        QQC2.CheckBox {
            id: showBatteryCheck
            Kirigami.FormData.label: i18n("Panel:")
            text: i18n("Show battery percentage on panel or tray icon")
        }

        QQC2.CheckBox {
            id: hideWhenDisconnectedCheck
            text: i18n("Mark widget passive in System Tray when disconnected")
        }

        QQC2.TextField {
            id: ctlPathField
            Kirigami.FormData.label: i18n("CLI path:")
            Layout.fillWidth: true
            placeholderText: i18n("Auto-detect sony-headphonesctl on PATH or ~/.local/bin")
        }

        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            text: i18n("Leave empty to use sony-headphonesctl from PATH or ~/.local/bin/sony-headphonesctl.")
        }
    }
}
