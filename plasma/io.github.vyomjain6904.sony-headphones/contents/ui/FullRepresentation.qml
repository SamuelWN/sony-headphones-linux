pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import "../code/Model.js" as Model

PlasmaExtras.Representation {
    id: root

    required property SonyService service

    readonly property var batteryRows: Model.batteryRows(service.status)
    readonly property var eqPresets: service.status.equalizer.availablePresets
    readonly property bool hasSoundControl: service.connected
        && (service.status.capabilities.noiseCancelling || service.status.capabilities.ambientSound)
    readonly property bool hasSoundSection: service.connected
        && (eqPresets.length > 0 || service.status.capabilities.dsee)
    readonly property string activeError: service.actionError !== ""
        ? service.actionError
        : service.status.lastError

    readonly property var noiseActions: {
        var actions = []
        if (!service.connected) return actions
        if (service.status.capabilities.noiseCancelling) {
            actions.push({
                key: Model.NOISE_ANC,
                label: i18n("ANC"),
                selected: service.noiseMode === Model.NOISE_ANC
            })
        }
        if (service.status.capabilities.ambientSound) {
            actions.push({
                key: Model.NOISE_AMBIENT,
                label: i18n("Ambient"),
                selected: service.noiseMode === Model.NOISE_AMBIENT
            })
        }
        actions.push({
            key: Model.NOISE_OFF,
            label: i18n("Off"),
            selected: service.noiseMode === Model.NOISE_OFF
        })
        return actions
    }

    readonly property var connectionActions: service.connected && service.status.capabilities.connectionMode ? [
        { key: "quality", label: i18n("Sound quality"), selected: service.connectionPriority === "quality" },
        { key: "stable", label: i18n("Stable connection"), selected: service.connectionPriority === "stable" }
    ] : []

    readonly property string headerSubtitle: {
        var text = Model.phaseLabel(service.status.phase)
        if (service.connected) {
            var details = []
            if (service.status.device.codec !== "" && service.status.device.codec !== "unknown") {
                details.push(Model.codecLabel(service.status.device.codec))
            }
            if (service.status.device.firmware !== "") {
                details.push(i18n("FW %1", service.status.device.firmware))
            }
            if (details.length > 0) {
                text += " · " + details.join(" · ")
            }
        }
        return text
    }

    Layout.minimumWidth: Kirigami.Units.gridUnit * 18
    Layout.minimumHeight: Kirigami.Units.gridUnit * 14
    Layout.preferredWidth: Kirigami.Units.gridUnit * 22
    Layout.preferredHeight: Math.min(Kirigami.Units.gridUnit * 32,
                                     Math.max(Kirigami.Units.gridUnit * 16,
                                              contentColumn.implicitHeight + Kirigami.Units.gridUnit * 5))
    collapseMarginsHint: true

    header: PlasmaExtras.PlasmoidHeading {
        RowLayout {
            anchors.fill: parent
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                source: "audio-headphones"
                Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                Layout.preferredHeight: Kirigami.Units.iconSizes.medium
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Kirigami.Heading {
                    Layout.fillWidth: true
                    level: 4
                    text: Model.deviceTitle(root.service.status)
                    elide: Text.ElideRight
                }

                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    text: root.headerSubtitle
                    font: Kirigami.Theme.smallFont
                    opacity: 0.72
                    elide: Text.ElideRight
                }
            }

            PlasmaComponents3.ToolButton {
                icon.name: "view-refresh"
                enabled: root.service.daemonReachable
                display: PlasmaComponents3.AbstractButton.IconOnly
                text: i18n("Refresh")
                onClicked: root.service.requestRefresh()
                PlasmaComponents3.ToolTip.visible: hovered
                PlasmaComponents3.ToolTip.text: i18n("Refresh device state")
            }
        }
    }

    PlasmaComponents3.ScrollView {
        id: scrollView
        anchors.fill: parent
        contentWidth: availableWidth

        ColumnLayout {
            id: contentColumn
            width: scrollView.availableWidth
            spacing: Kirigami.Units.largeSpacing

            Item { Layout.preferredHeight: Kirigami.Units.smallSpacing }

            Kirigami.InlineMessage {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                Layout.rightMargin: Kirigami.Units.largeSpacing
                visible: root.activeError !== ""
                type: Kirigami.MessageType.Error
                text: root.activeError
            }

            // Battery section
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                Layout.rightMargin: Kirigami.Units.largeSpacing
                visible: root.batteryRows.length > 0
                spacing: Kirigami.Units.smallSpacing

                SectionHeading { text: i18n("Battery") }

                Repeater {
                    model: root.batteryRows

                    RowLayout {
                        id: batteryRow
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing

                        readonly property bool isLow: modelData.value.level >= 0
                            && modelData.value.level <= 20
                            && modelData.value.charging !== "yes"

                        PlasmaComponents3.Label {
                            text: batteryRow.modelData.label
                            Layout.preferredWidth: Kirigami.Units.gridUnit * 5
                            elide: Text.ElideRight
                        }

                        PlasmaComponents3.ProgressBar {
                            Layout.fillWidth: true
                            from: 0
                            to: 100
                            value: batteryRow.modelData.value.level === Model.UNKNOWN_LEVEL
                                ? 0
                                : batteryRow.modelData.value.level
                        }

                        PlasmaComponents3.Label {
                            text: Model.levelText(batteryRow.modelData.value.level)
                            color: batteryRow.isLow ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                            horizontalAlignment: Text.AlignRight
                            Layout.preferredWidth: Kirigami.Units.gridUnit * 2.5
                        }

                        PlasmaComponents3.Label {
                            visible: Model.chargingLabel(batteryRow.modelData.value.charging) !== ""
                            text: Model.chargingLabel(batteryRow.modelData.value.charging)
                            font: Kirigami.Theme.smallFont
                            opacity: 0.72
                        }
                    }
                }
            }

            // Sound control (ANC / Ambient / Off + Ambient level + Focus on voice)
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                Layout.rightMargin: Kirigami.Units.largeSpacing
                visible: root.hasSoundControl
                spacing: Kirigami.Units.smallSpacing

                SectionHeading { text: i18n("Sound Control") }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing

                    Repeater {
                        model: root.noiseActions

                        PlasmaComponents3.Button {
                            id: noiseButton
                            required property var modelData
                            Layout.fillWidth: true
                            text: modelData.label
                            checkable: true
                            checked: modelData.selected === true
                            onClicked: root.service.setNoiseMode(modelData.key)
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    visible: root.service.connected && root.service.status.capabilities.ambientSound
                    spacing: 2

                    RowLayout {
                        Layout.fillWidth: true

                        PlasmaComponents3.Label {
                            text: i18n("Ambient level")
                            Layout.fillWidth: true
                        }

                        PlasmaComponents3.Label {
                            text: String(ambientSlider.pressed ? Math.round(ambientSlider.value) : root.service.ambientLevel)
                            font: Kirigami.Theme.smallFont
                            opacity: 0.75
                        }
                    }

                    PlasmaComponents3.Slider {
                        id: ambientSlider
                        Layout.fillWidth: true
                        from: 1
                        to: 20
                        stepSize: 1
                        snapMode: PlasmaComponents3.Slider.SnapAlways
                        value: root.service.ambientLevel
                        onPressedChanged: {
                            if (!pressed) {
                                root.service.setAmbientLevel(Math.round(value))
                            }
                        }
                        Binding {
                            target: ambientSlider
                            property: "value"
                            value: root.service.ambientLevel
                            when: !ambientSlider.pressed
                        }
                    }
                }

                SwitchRow {
                    visible: root.service.connected && root.service.status.capabilities.ambientSound
                    title: i18n("Focus on voice")
                    subtitle: i18n("Prioritize voices in ambient mode")
                    checked: root.service.focusOnVoice
                    onToggledByUser: function(nextValue) { root.service.setFocusOnVoice(nextValue) }
                }
            }

            // Speak-to-Chat
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                Layout.rightMargin: Kirigami.Units.largeSpacing
                visible: root.service.connected && root.service.status.capabilities.speakToChat
                spacing: Kirigami.Units.smallSpacing

                SwitchRow {
                    title: i18n("Speak-to-Chat")
                    subtitle: i18n("Pause or lower audio when you speak")
                    checked: root.service.speakToChat
                    onToggledByUser: function(nextValue) { root.service.setSpeakToChat(nextValue) }
                }
            }

            // Sound (EQ Presets + DSEE)
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                Layout.rightMargin: Kirigami.Units.largeSpacing
                visible: root.hasSoundSection
                spacing: Kirigami.Units.smallSpacing

                SectionHeading { text: i18n("Sound") }

                GridLayout {
                    Layout.fillWidth: true
                    visible: root.eqPresets.length > 0
                    columns: 2
                    columnSpacing: Kirigami.Units.smallSpacing
                    rowSpacing: Kirigami.Units.smallSpacing

                    Repeater {
                        model: root.eqPresets

                        PlasmaComponents3.Button {
                            id: presetButton
                            required property string modelData
                            Layout.fillWidth: true
                            text: Model.presetLabel(modelData)
                            checkable: true
                            checked: root.service.equalizerPreset === modelData
                            onClicked: root.service.setEqualizerPreset(modelData)
                        }
                    }
                }

                SwitchRow {
                    visible: root.service.connected && root.service.status.capabilities.dsee
                    title: i18n("DSEE")
                    subtitle: root.service.status.equalizer.dseeType !== "unknown"
                        ? root.service.status.equalizer.dseeType
                        : ""
                    checked: root.service.dseeEnabled
                    onToggledByUser: function(nextValue) { root.service.setDsee(nextValue) }
                }
            }

            // Volume
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                Layout.rightMargin: Kirigami.Units.largeSpacing
                visible: root.service.connected && root.service.status.capabilities.playbackVolume
                spacing: Kirigami.Units.smallSpacing

                SectionHeading { text: i18n("Volume") }

                RowLayout {
                    Layout.fillWidth: true

                    PlasmaComponents3.Label {
                        text: i18n("Headphone volume")
                        Layout.fillWidth: true
                    }

                    PlasmaComponents3.Label {
                        text: String(volumeSlider.pressed ? Math.round(volumeSlider.value) : root.service.volume) + "%"
                        font: Kirigami.Theme.smallFont
                        opacity: 0.75
                    }
                }

                PlasmaComponents3.Slider {
                    id: volumeSlider
                    Layout.fillWidth: true
                    from: 0
                    to: 100
                    stepSize: 1
                    value: root.service.volume
                    onPressedChanged: {
                        if (!pressed) {
                            root.service.setVolume(Math.round(value))
                        }
                    }
                    Binding {
                        target: volumeSlider
                        property: "value"
                        value: root.service.volume
                        when: !volumeSlider.pressed
                    }
                }
            }

            // Connection priority
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                Layout.rightMargin: Kirigami.Units.largeSpacing
                visible: root.connectionActions.length > 0
                spacing: Kirigami.Units.smallSpacing

                SectionHeading { text: i18n("Connection") }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing

                    Repeater {
                        model: root.connectionActions

                        PlasmaComponents3.Button {
                            id: connButton
                            required property var modelData
                            Layout.fillWidth: true
                            text: modelData.label
                            checkable: true
                            checked: modelData.selected === true
                            onClicked: root.service.setConnectionPriority(modelData.key)
                        }
                    }
                }
            }

            // Disconnected / daemon unreachable placeholder
            PlasmaExtras.PlaceholderMessage {
                Layout.fillWidth: true
                Layout.margins: Kirigami.Units.largeSpacing
                visible: !root.service.connected
                iconName: root.service.daemonReachable ? "audio-headphones" : "network-disconnect"
                text: root.service.daemonReachable
                    ? Model.phaseLabel(root.service.status.phase)
                    : i18n("Service not running")
                explanation: root.service.daemonReachable
                    ? i18n("Connect a compatible Sony headset and keep this popup open while the control channel initializes.")
                    : i18n("Start sony-headphonesd (systemctl --user start sony-headphones.service) to discover and control your headset.")
            }

            Item { Layout.preferredHeight: Kirigami.Units.smallSpacing }
        }
    }

    component SectionHeading: Kirigami.Heading {
        Layout.fillWidth: true
        level: 5
        opacity: 0.75
    }

    component SwitchRow: RowLayout {
        id: switchRow
        property string title: ""
        property string subtitle: ""
        property bool checked: false
        signal toggledByUser(bool nextValue)

        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: switchRow.title
                elide: Text.ElideRight
            }

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                visible: switchRow.subtitle !== ""
                text: switchRow.subtitle
                font: Kirigami.Theme.smallFont
                opacity: 0.7
                wrapMode: Text.WordWrap
            }
        }

        PlasmaComponents3.Switch {
            checked: switchRow.checked
            onToggled: switchRow.toggledByUser(checked)
        }
    }
}
