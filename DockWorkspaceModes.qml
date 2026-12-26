import QtQuick
import Quickshell.Hyprland
import Quickshell.Io

Item {
  id: modeTracker
  visible: false

  // Each workspace's layout is read once and cached. It only changes through
  // the layout commands, which ask the dock to refresh, or a config reload.
  // A refresh reads every layout again but keeps the old ones until the new
  // ones arrive: a theme switch reloads the config, and clearing them would
  // hide the dock in the middle of the switch.
  property var modes: ({})
  property var readModes: ({})
  property var pendingModes: []
  property int modeGeneration: 0
  property int modeProcWorkspace: -1
  property int modeProcGeneration: 0
  property bool modeProcStale: false

  function isFloating(workspaceId) {
    return modeTracker.modes[workspaceId] === "floating"
  }

  function readMode(workspaceId, force) {
    if (!(workspaceId >= 1)) return
    if (!force && modeTracker.readModes[workspaceId]) return
    modeTracker.readModes[workspaceId] = true
    if (modeProc.running && modeTracker.modeProcWorkspace === workspaceId) {
      modeTracker.modeProcStale = true
    }
    if (modeTracker.pendingModes.indexOf(workspaceId) < 0) {
      modeTracker.pendingModes.push(workspaceId)
    }
    modeTracker.readNextMode()
  }

  function readNextMode() {
    if (modeProc.running || modeTracker.pendingModes.length === 0) return
    modeTracker.modeProcWorkspace = modeTracker.pendingModes.shift()
    modeTracker.modeProcGeneration = modeTracker.modeGeneration
    modeTracker.modeProcStale = false
    modeProc.command = ["omarchy-hyprland-workspace-layout-current", String(modeTracker.modeProcWorkspace)]
    modeProc.running = true
  }

  function refresh() {
    modeTracker.readModes = ({})
    modeTracker.pendingModes = []
    modeTracker.modeGeneration++
    modeTracker.modeProcStale = false
    var monitors = Hyprland.monitors.values
    for (var i = 0; i < monitors.length; i++) {
      if (monitors[i].activeWorkspace) modeTracker.readMode(monitors[i].activeWorkspace.id)
    }
    // Read the rest ahead of time, so the dock shows or hides the moment the
    // user switches to one.
    var workspaces = Hyprland.workspaces.values
    for (var j = 0; j < workspaces.length; j++) modeTracker.readMode(workspaces[j].id)
  }

  Process {
    id: modeProc
    stdout: StdioCollector {
      onStreamFinished: {
        var mode = text.trim()
        // A read that started before a refresh or forced re-read may predate the change.
        if (modeTracker.modeProcGeneration !== modeTracker.modeGeneration || modeTracker.modeProcStale) return
        // A failed read is tried again the next time it is asked for.
        if (!mode) {
          delete modeTracker.readModes[modeTracker.modeProcWorkspace]
          return
        }
        var next = Object.assign({}, modeTracker.modes)
        next[modeTracker.modeProcWorkspace] = mode
        modeTracker.modes = next
      }
    }
    // Deferred: the process still reports running while it signals exit.
    onExited: Qt.callLater(modeTracker.readNextMode)
  }
}
