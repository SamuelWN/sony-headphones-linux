pragma ComponentBehavior: Bound

import QtCore
import QtQuick
import Qt.labs.folderlistmodel
import org.kde.plasma.plasma5support as Plasma5Support
import "../code/Model.js" as Model

Item {
    id: root

    property string ctlPath: ""
    property bool panelOpen: false

    property var status: Model.defaultStatus()
    property bool daemonReachable: false
    property string actionError: ""

    property string _pendingField: ""
    property var _pendingValue: null
    property var _queued: null
    property bool _commandRunning: false
    property string _activeCommand: ""
    property int _commandSeq: 0
    property int _readSeq: 0

    readonly property url stateDirUrl: {
        var base = String(StandardPaths.writableLocation(StandardPaths.GenericStateLocation) || "")
        if (base === "") {
            var home = String(StandardPaths.writableLocation(StandardPaths.HomeLocation) || "")
            if (home !== "") {
                base = home.replace(/\/+$/, "") + "/.local/state"
            }
        }
        if (base === "") return ""
        return base.replace(/\/+$/, "") + "/sony-headphones"
    }
    readonly property url statusFileUrl: stateDirUrl.toString() !== ""
        ? stateDirUrl.toString() + "/status.json"
        : ""

    readonly property bool busy: _commandRunning
    readonly property bool connected: status.connected
    readonly property string noiseMode: _pendingField === "noiseMode" ? _pendingValue : status.noise.mode
    readonly property int ambientLevel: _pendingField === "ambientLevel" ? _pendingValue : status.noise.ambientLevel
    readonly property bool focusOnVoice: _pendingField === "focusOnVoice" ? _pendingValue : status.noise.focusOnVoice
    readonly property bool speakToChat: _pendingField === "speakToChat" ? _pendingValue : status.speakToChat.enabled
    readonly property bool dseeEnabled: _pendingField === "dseeEnabled" ? _pendingValue : status.equalizer.dseeEnabled
    readonly property string equalizerPreset: _pendingField === "equalizerPreset" ? _pendingValue : status.equalizer.preset
    readonly property string connectionPriority: _pendingField === "connectionPriority" ? _pendingValue : status.connection.priority
    readonly property int volume: _pendingField === "volume" ? _pendingValue : status.playback.volume

    readonly property int settleHoldMs: 4000
    readonly property int actionErrorMs: 3500

    function _reported(field) {
        if (field === "noiseMode") return status.noise.mode
        if (field === "ambientLevel") return status.noise.ambientLevel
        if (field === "focusOnVoice") return status.noise.focusOnVoice
        if (field === "speakToChat") return status.speakToChat.enabled
        if (field === "dseeEnabled") return status.equalizer.dseeEnabled
        if (field === "equalizerPreset") return status.equalizer.preset
        if (field === "connectionPriority") return status.connection.priority
        if (field === "volume") return status.playback.volume
        return undefined
    }

    function _shellQuote(value) {
        return "'" + String(value).replace(/'/g, "'\\''") + "'"
    }

    function _buildCommand(args) {
        var quotedArgs = []
        for (var i = 0; i < args.length; ++i) {
            quotedArgs.push(_shellQuote(args[i]))
        }
        var argString = quotedArgs.join(" ")
        var customPath = String(ctlPath || "").trim()
        // Append a harmless comment with a monotonically increasing token so
        // Plasma5Support's executable DataEngine treats repeated identical
        // invocations as distinct command sources.
        _commandSeq += 1
        var tag = " # sony-cmd-" + _commandSeq
        if (customPath !== "") {
            return "exec " + _shellQuote(customPath) + " " + argString + tag
        }
        return "if command -v sony-headphonesctl >/dev/null 2>&1; then "
            + "exec sony-headphonesctl " + argString
            + "; elif [ -x \"$HOME/.local/bin/sony-headphonesctl\" ]; then "
            + "exec \"$HOME/.local/bin/sony-headphonesctl\" " + argString
            + "; else printf '%s\\n' 'sony-headphonesctl not found on PATH or ~/.local/bin' >&2; exit 127; fi"
            + tag
    }

    function applyLine(raw) {
        var parsed = Model.parseStatus(raw)
        if (!parsed.ok) {
            daemonReachable = true
            status = parsed
            return
        }
        daemonReachable = true
        status = parsed
        if (_pendingField !== "" && _reported(_pendingField) === _pendingValue) {
            clearPending()
        }
    }

    function stateGone() {
        daemonReachable = false
        status = Model.defaultStatus()
    }

    function clearPending() {
        _pendingField = ""
        _pendingValue = null
        settleTimer.stop()
    }

    // Reads status.json in-process via Qt 6.7+ TextDocument.source (no shell polling
    // and no QML_XHR_ALLOW_FILE_READ environment variable required).
    // A changing URL fragment forces QQuickTextDocument to re-read the local file
    // without clearing source or flickering stateGone().
    function refresh() {
        var url = statusFileUrl.toString()
        if (url === "") {
            stateGone()
            return
        }
        _readSeq += 1
        statusReader.textDocument.modified = false
        statusReader.textDocument.source = url + "#r=" + _readSeq
    }

    function _send(args, field, optimistic) {
        if (!args || args.length === 0) return
        var request = { args: args, field: field || "", optimistic: optimistic }
        if (_commandRunning) {
            _queued = request
            if (request.field !== "") {
                _pendingValue = request.optimistic
                _pendingField = request.field
                settleTimer.restart()
            }
            return
        }

        if (request.field !== "") {
            _pendingValue = request.optimistic
            _pendingField = request.field
            settleTimer.restart()
        }
        actionError = ""
        var command = _buildCommand(request.args)
        _activeCommand = command
        _commandRunning = true
        executable.connectSource(command)
    }

    function setPanelOpen(opened) {
        panelOpen = opened === true
        _send([panelOpen ? "panel-open" : "panel-close"], "", null)
        if (panelOpen) refresh()
    }

    function requestRefresh() { _send(["refresh"], "", null) }

    function setNoiseMode(mode) { _send(Model.noiseArgs(mode), "noiseMode", mode) }

    function setAmbientLevel(level) {
        var value = Model.clamp(Math.round(level), 1, 20)
        _send(Model.ambientArgs(value), "ambientLevel", value)
    }

    function setFocusOnVoice(enabled) {
        _send(Model.toggleArgs("focus-on-voice", enabled), "focusOnVoice", enabled === true)
    }

    function setSpeakToChat(enabled) {
        _send(Model.toggleArgs("speak-to-chat", enabled), "speakToChat", enabled === true)
    }

    function setDsee(enabled) {
        _send(Model.toggleArgs("dsee", enabled), "dseeEnabled", enabled === true)
    }

    function setEqualizerPreset(preset) {
        var slug = String(preset || "")
        if (!/^[a-z0-9_]+$/.test(slug)) return
        if (status.equalizer.availablePresets.indexOf(slug) < 0) return
        _send(["eq-preset", slug], "equalizerPreset", slug)
    }

    function setConnectionPriority(priority) {
        if (priority !== "quality" && priority !== "stable") return
        _send(["connection", priority], "connectionPriority", priority)
    }

    function setVolume(value) {
        var canonical = Model.canonicalVolumePercent(value)
        _send(Model.volumeArgs(canonical), "volume", canonical)
    }

    function cycleNoiseMode() {
        if (!connected) return
        if (status.capabilities.noiseCancelling && noiseMode !== Model.NOISE_ANC) {
            setNoiseMode(Model.NOISE_ANC)
        } else if (status.capabilities.ambientSound && noiseMode !== Model.NOISE_AMBIENT) {
            setNoiseMode(Model.NOISE_AMBIENT)
        } else {
            setNoiseMode(Model.NOISE_OFF)
        }
    }

    Component.onCompleted: refresh()

    TextEdit {
        id: statusReader
        visible: false
        textFormat: TextEdit.PlainText

        Connections {
            target: statusReader.textDocument
            function onStatusChanged() {
                var docStatus = statusReader.textDocument.status
                if (docStatus === TextDocument.Loaded) {
                    if (statusReader.textDocument.source.toString() === "") return
                    root.applyLine(statusReader.text)
                } else if (docStatus === TextDocument.ReadError || docStatus === TextDocument.NonLocalFileError) {
                    if (statusReader.textDocument.source.toString() === "") return
                    root.stateGone()
                }
            }
        }
    }

    FolderListModel {
        id: stateDirModel
        folder: root.stateDirUrl
        showDirs: false
        showFiles: true
        showHidden: true
        onCountChanged: reloadDebounce.restart()
        onStatusChanged: if (status === FolderListModel.Ready) reloadDebounce.restart()
    }

    Timer {
        id: reloadDebounce
        interval: 60
        repeat: false
        onTriggered: root.refresh()
    }

    // In-process TextDocument safety net while the popup is open or the
    // daemon is actively connected/transitioning; never invokes a shell.
    Timer {
        id: activeReadTimer
        interval: root.panelOpen ? 1000 : 4000
        repeat: true
        running: root.panelOpen || root.connected || (root.daemonReachable && root.status.phase !== Model.PHASE_IDLE)
        onTriggered: root.refresh()
    }

    Timer {
        id: settleTimer
        interval: root.settleHoldMs
        repeat: false
        onTriggered: {
            root.clearPending()
            root.refresh()
        }
    }

    Timer {
        id: errorTimer
        interval: root.actionErrorMs
        repeat: false
        onTriggered: root.actionError = ""
    }

    Plasma5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []

        onNewData: function(sourceName, data) {
            executable.disconnectSource(sourceName)
            if (sourceName !== root._activeCommand) return
            root._activeCommand = ""
            root._commandRunning = false

            var exitCode = data && data["exit code"] !== undefined ? Number(data["exit code"]) : 1
            var stderrText = data && data["stderr"] ? String(data["stderr"]) : ""
            if (exitCode !== 0) {
                root.clearPending()
                root.actionError = Model.elideError(stderrText || "sony-headphonesctl rejected the command")
                errorTimer.restart()
            }
            root.refresh()
            if (root._queued) {
                var next = root._queued
                root._queued = null
                Qt.callLater(function() {
                    root._send(next.args, next.field, next.optimistic)
                })
            }
        }
    }
}
