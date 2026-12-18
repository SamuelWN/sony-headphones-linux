pragma ComponentBehavior: Bound

import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import "../code/Model.js" as Model

PlasmoidItem {
    id: root

    readonly property bool inPanel: [
        PlasmaCore.Types.TopEdge,
        PlasmaCore.Types.RightEdge,
        PlasmaCore.Types.BottomEdge,
        PlasmaCore.Types.LeftEdge
    ].indexOf(Plasmoid.location) >= 0

    readonly property bool hideWhenDisconnected: Plasmoid.configuration.hideWhenDisconnected === true
    readonly property bool showBatteryInPanel: Plasmoid.configuration.showBatteryInPanel !== false

    Plasmoid.icon: inPanel ? "audio-headphones-symbolic" : "audio-headphones"
    Plasmoid.status: {
        if (sony.connected || sony.status.phase !== Model.PHASE_IDLE || root.expanded) {
            return PlasmaCore.Types.ActiveStatus
        }
        return hideWhenDisconnected ? PlasmaCore.Types.PassiveStatus : PlasmaCore.Types.ActiveStatus
    }

    toolTipMainText: Model.deviceTitle(sony.status)
    toolTipSubText: {
        if (!sony.daemonReachable) {
            return i18n("sony-headphonesd is not running")
        }
        if (!sony.connected) {
            return Model.phaseLabel(sony.status.phase)
        }
        var parts = []
        var best = Model.bestBattery(sony.status)
        if (best !== Model.UNKNOWN_LEVEL) {
            parts.push(Model.levelText(best))
        }
        if (sony.noiseMode !== Model.NOISE_UNKNOWN) {
            parts.push(Model.noiseLabel(sony.noiseMode))
        }
        return parts.length > 0 ? parts.join(" · ") : Model.phaseLabel(sony.status.phase)
    }

    SonyService {
        id: sony
        ctlPath: String(Plasmoid.configuration.ctlPath || "")
    }

    onExpandedChanged: {
        sony.setPanelOpen(root.expanded)
    }

    Component.onDestruction: {
        if (root.expanded) {
            sony.setPanelOpen(false)
        }
    }

    compactRepresentation: CompactRepresentation {
        plasmoidItem: root
        service: sony
        showBatteryInPanel: root.showBatteryInPanel
    }

    fullRepresentation: FullRepresentation {
        service: sony
    }
}
