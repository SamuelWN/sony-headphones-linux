pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import "../code/Model.js" as Model

Item {
    id: root

    required property PlasmoidItem plasmoidItem
    required property SonyService service
    property bool showBatteryInPanel: true

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property bool inPanel: [
        PlasmaCore.Types.TopEdge,
        PlasmaCore.Types.RightEdge,
        PlasmaCore.Types.BottomEdge,
        PlasmaCore.Types.LeftEdge
    ].indexOf(Plasmoid.location) >= 0
    readonly property bool forcesSquare: Boolean(
        Plasmoid.containmentDisplayHints & PlasmaCore.Types.ContainmentForcesSquarePlasmoids)
    readonly property bool inlineMode: !forcesSquare && !vertical

    readonly property int batteryLevel: Model.bestBattery(service.status)
    readonly property bool hasBattery: service.connected && batteryLevel !== Model.UNKNOWN_LEVEL
    readonly property bool lowBattery: hasBattery
        && batteryLevel <= 20
        && service.status.battery.main.charging !== "yes"
    readonly property bool showInlineLabel: inlineMode && showBatteryInPanel && hasBattery
    readonly property bool showBadgeLabel: !inlineMode && showBatteryInPanel && hasBattery
    readonly property bool busyPhase: service.status.phase === Model.PHASE_DISCOVERING
        || service.status.phase === Model.PHASE_CONNECTING
        || service.status.phase === Model.PHASE_SYNCING

    clip: true

    Layout.minimumWidth: inlineMode ? inlineRow.implicitWidth : Kirigami.Units.iconSizes.small
    Layout.minimumHeight: inlineMode ? inlineRow.implicitHeight : Kirigami.Units.iconSizes.small
    Layout.preferredWidth: inlineMode ? inlineRow.implicitWidth : Kirigami.Units.iconSizes.medium
    Layout.preferredHeight: inlineMode ? inlineRow.implicitHeight : Kirigami.Units.iconSizes.medium
    implicitWidth: inlineMode ? inlineRow.implicitWidth : Kirigami.Units.iconSizes.medium
    implicitHeight: inlineMode ? inlineRow.implicitHeight : Kirigami.Units.iconSizes.medium

    MouseArea {
        id: clickArea
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        hoverEnabled: true

        onClicked: function(mouse) {
            if (mouse.button === Qt.LeftButton) {
                root.plasmoidItem.expanded = !root.plasmoidItem.expanded
            } else if (mouse.button === Qt.MiddleButton && root.service.connected) {
                root.service.cycleNoiseMode()
            }
        }
    }

    // Standalone horizontal panel layout: icon + inline percentage label.
    RowLayout {
        id: inlineRow
        visible: root.inlineMode
        anchors.centerIn: parent
        spacing: Kirigami.Units.smallSpacing

        Item {
            Layout.preferredWidth: Math.min(root.height > 0 ? root.height : Kirigami.Units.iconSizes.smallMedium,
                                            Kirigami.Units.iconSizes.medium)
            Layout.preferredHeight: Layout.preferredWidth

            Kirigami.Icon {
                anchors.fill: parent
                source: root.inPanel ? "audio-headphones-symbolic" : "audio-headphones"
                active: clickArea.containsMouse || root.plasmoidItem.expanded
                opacity: root.service.connected || root.busyPhase ? 1.0 : 0.55
            }

            Rectangle {
                visible: root.service.status.phase === Model.PHASE_ERROR || root.lowBattery
                width: Math.max(6, Math.round(parent.width * 0.3))
                height: width
                radius: width / 2
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                color: Kirigami.Theme.negativeTextColor
            }
        }

        PlasmaComponents3.Label {
            visible: root.showInlineLabel
            text: Model.levelText(root.batteryLevel)
            color: root.lowBattery ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
            font.pixelSize: Math.max(Kirigami.Theme.smallFont.pixelSize,
                                     Math.round(Kirigami.Theme.defaultFont.pixelSize * 0.9))
            verticalAlignment: Text.AlignVCenter
        }
    }

    // Square System Tray / vertical panel layout: stays strictly inside root bounds.
    Item {
        id: squareBox
        visible: !root.inlineMode
        anchors.fill: parent

        Kirigami.Icon {
            id: squareIcon
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: root.showBadgeLabel ? 0 : Math.round((parent.height - height) / 2)
            width: root.showBadgeLabel
                ? Math.max(12, Math.round(Math.min(parent.width, parent.height) * 0.72))
                : Math.min(parent.width, parent.height)
            height: width
            source: root.inPanel ? "audio-headphones-symbolic" : "audio-headphones"
            active: clickArea.containsMouse || root.plasmoidItem.expanded
            opacity: root.service.connected || root.busyPhase ? 1.0 : 0.55
        }

        Rectangle {
            visible: root.service.status.phase === Model.PHASE_ERROR
                || (root.lowBattery && !root.showBadgeLabel)
            width: Math.max(5, Math.round(Math.min(parent.width, parent.height) * 0.28))
            height: width
            radius: width / 2
            anchors.right: parent.right
            anchors.top: parent.top
            color: Kirigami.Theme.negativeTextColor
        }

        Rectangle {
            id: batteryBadge
            visible: root.showBadgeLabel
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            width: parent.width
            height: Math.max(9, Math.round(parent.height * 0.44))
            radius: Math.round(height / 3)
            color: root.lowBattery
                ? Kirigami.Theme.negativeBackgroundColor
                : Qt.rgba(Kirigami.Theme.backgroundColor.r,
                          Kirigami.Theme.backgroundColor.g,
                          Kirigami.Theme.backgroundColor.b,
                          0.88)
            border.width: 1
            border.color: root.lowBattery
                ? Kirigami.Theme.negativeTextColor
                : Qt.rgba(Kirigami.Theme.textColor.r,
                          Kirigami.Theme.textColor.g,
                          Kirigami.Theme.textColor.b,
                          0.28)

            Text {
                id: badgeText
                anchors.fill: parent
                anchors.leftMargin: 2
                anchors.rightMargin: 2
                text: Model.levelText(root.batteryLevel)
                color: root.lowBattery ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                font.pixelSize: Math.max(8, Math.round(batteryBadge.height * 0.82))
                font.bold: true
                fontSizeMode: Text.Fit
                minimumPixelSize: 6
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
    }
}
