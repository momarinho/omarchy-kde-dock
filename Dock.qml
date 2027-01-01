import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Commons
import "DockModel.js" as DockModel

// An app dock: pinned apps, running apps, and a grid of every app. A floating
// workspace has no tiles to hand the apps out, so the dock is a place to find
// them there. Tiled workspaces get it too, unless turned off. It stays out
// on an empty workspace and hides once there is a window, and it is where
// minimized windows wait.
Item {
  id: root

  property var shell: null
  property var manifest: null

  property var _userShellConfig: ({})
  property var _defaultShellConfig: ({})
  readonly property var appLibrary: shell ? shell.appLibrary : null
  readonly property var baseDockConfig: shell && shell.shellConfig && shell.shellConfig.dock
    ? shell.shellConfig.dock
    : (_userShellConfig && _userShellConfig.dock ? _userShellConfig.dock : ({}))
  // Optimistic overrides applied immediately when setDockOption() runs, so
  // toggles reflect right away without waiting for shell.json to reload.
  property var _pendingDockOptions: ({})
  readonly property var dockConfig: {
    var base = root.baseDockConfig || ({})
    var pending = root._pendingDockOptions
    var keys = Object.keys(pending)
    if (keys.length === 0) return base
    var merged = Object.assign({}, base)
    for (var i = 0; i < keys.length; i++) merged[keys[i]] = pending[keys[i]]
    return merged
  }
  onBaseDockConfigChanged: {
    var base = root.baseDockConfig || ({})
    var pending = root._pendingDockOptions
    var keys = Object.keys(pending)
    if (keys.length === 0) return
    var remaining = ({})
    var changed = false
    for (var i = 0; i < keys.length; i++) {
      var k = keys[i]
      if (JSON.stringify(base[k]) === JSON.stringify(pending[k])) {
        changed = true
      } else {
        remaining[k] = pending[k]
      }
    }
    if (changed) root._pendingDockOptions = remaining
  }
  readonly property var defaultDockConfig: shell && shell.defaultsConfig && shell.defaultsConfig.dock
    ? shell.defaultsConfig.dock
    : (_defaultShellConfig && _defaultShellConfig.dock ? _defaultShellConfig.dock : ({}))

  FileView {
    id: defaultShellConfigFile
    path: (Quickshell.env("OMARCHY_PATH") || "/usr/share/omarchy") + "/config/omarchy/shell.json"
    watchChanges: true
    printErrors: false
    onLoaded: {
      try { root._defaultShellConfig = JSON.parse(text()) } catch (e) { root._defaultShellConfig = ({}) }
    }
    onFileChanged: reload()
  }

  FileView {
    id: userShellConfigFile
    path: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/omarchy/shell.json"
    watchChanges: true
    printErrors: false
    onLoaded: {
      try { root._userShellConfig = JSON.parse(text()) } catch (e) { root._userShellConfig = ({}) }
    }
    onLoadFailed: root._userShellConfig = ({})
    onFileChanged: reload()
  }
  readonly property string position: DockModel.normalizePosition(dockConfig.position)
  readonly property bool vertical: DockModel.isVertical(position)
  readonly property string visibility: DockModel.normalizeVisibility(dockConfig.visibility, dockConfig.autohide)
  readonly property bool extend: dockConfig.extend === true
  readonly property bool caelestiaStyle: dockConfig.caelestia === true
  readonly property string barPosition: {
    var raw = shell && shell.shellConfig && shell.shellConfig.bar && shell.shellConfig.bar.position
      ? shell.shellConfig.bar.position
      : (_userShellConfig && _userShellConfig.bar && _userShellConfig.bar.position ? _userShellConfig.bar.position : "top")
    var p = String(raw || "top").toLowerCase()
    return (p === "left" || p === "right" || p === "top" || p === "bottom") ? p : "top"
  }
  readonly property string barBackground: {
    var barCfg = shell && shell.shellConfig && shell.shellConfig.bar
      ? shell.shellConfig.bar
      : (_userShellConfig && _userShellConfig.bar ? _userShellConfig.bar : null)
    if (!barCfg) return "opaque"
    var bg = barCfg.background ? String(barCfg.background).toLowerCase() : (barCfg.transparent === true ? "none" : "opaque")
    return (bg === "opaque" || bg === "glassy" || bg === "none") ? bg : "opaque"
  }
  readonly property bool windowPreviews: dockConfig.windowPreviews !== false
  readonly property bool showDesktopButton: dockConfig.showDesktopButton !== false
  readonly property string align: DockModel.normalizeAlign(dockConfig.align)
  readonly property string iconSize: DockModel.normalizeIconSize(dockConfig.iconSize)
  // Auto unless set to glassy or none, or turned on or off as the
  // backdrop it used to be.
  readonly property string background: dockConfig.background || (dockConfig.backdrop === false ? "none" : dockConfig.backdrop === true ? "glassy" : "auto")
  // Hyprland blurs behind the dock only while its toggle follows a dock that is
  // turned on and may show its shelf, so whatever wrote shell.json, the shell
  // brings it along, from its first start onwards.
  readonly property bool blurred: background !== "none" && visibility !== "off"
  onBlurredChanged: Util.execDetached("omarchy-dock sync-glass")

  // A dock being dragged by its apps button: the screen it is on, the edge it
  // would land on, and its size, for the outline that previews the move.
  property var moveScreen: null
  property string moveEdge: ""
  property real moveLength: 0
  property real moveThickness: 0

  // The dock's order for the session, as desktop ids, set when the user moves
  // an app: a drag moves it, and keeping it in the dock puts it at the end. An
  // app the order does not know yet goes at the end. Pins are saved in this
  // order.
  property var order: []

  // A reorder shows at once rather than when the saved config comes back.
  // Pins saved from outside the dock in another order, such as a reset to the
  // defaults, take over from the session's order.
  property var pendingPins: null
  onDockConfigChanged: {
    if (!pendingPins && !DockModel.orderKeepsPins(order, DockModel.pinnedIds(dockConfig, defaultDockConfig))) order = []
    pendingPins = null
  }

  // Entries that can claim a terminal app's window: those run in a terminal,
  // and those that hand the terminal an app id of their own.
  readonly property var terminalEntries: {
    var values = DesktopEntries.applications.values
    var out = []
    for (var i = 0; i < values.length; i++) {
      var entry = values[i]
      if (entry.runInTerminal || String(entry.execString || "").indexOf("--app-id=") >= 0)
        out.push({ id: entry.id, execString: entry.execString, command: entry.command, runInTerminal: entry.runInTerminal })
    }
    return out
  }

  // Entries that name a web app's window, which can claim that app's other
  // windows.
  readonly property var webAppEntries: {
    var values = DesktopEntries.applications.values
    var out = []
    for (var i = 0; i < values.length; i++) {
      var entry = values[i]
      if (String(entry.startupClass || "").indexOf("chrome-") === 0)
        out.push({ id: entry.id, startupClass: entry.startupClass })
    }
    return out
  }

  function entryForAppId(appId) {
    var entry = DesktopEntries.heuristicLookup(appId)
    if (entry) return entry
    var id = DockModel.claimingEntryId(appId, root.terminalEntries) || DockModel.webAppEntryId(appId, root.webAppEntries)
    return id ? DesktopEntries.byId(id) : null
  }

  // A pinned app that is not installed has nothing to launch, so it is left
  // out until it is. Windows are matched to the desktop entry that claims them.
  readonly property var items: {
    var appsRevision = DesktopEntries.applications.values.length
    var pinned = (root.pendingPins || DockModel.pinnedIds(dockConfig, defaultDockConfig)).filter(function(id) {
      return !!DesktopEntries.byId(id)
    })

    var windows = []
    var toplevels = Hyprland.toplevels.values
    for (var i = 0; i < toplevels.length; i++) {
      var toplevel = toplevels[i].wayland
      if (!toplevel || !toplevel.appId) continue
      var workspace = toplevels[i].workspace
      var minimized = !!workspace && DockModel.isMinimizedWorkspace(workspace.name)
      // A dialog belongs to its parent's window and has no place of its own,
      // unless it is minimized: the dock is then the only way back to it.
      if (toplevel.parent && !minimized) continue
      var entry = root.entryForAppId(toplevel.appId)
      var ipc = toplevels[i].lastIpcObject
      windows.push({
        key: entry ? DockModel.standInKey(entry.id, entry.categories, pinned) : toplevel.appId,
        hasEntry: !!entry && !entry.noDisplay,
        workspaceId: workspace ? workspace.id : -1,
        minimized: minimized,
        floating: !!(ipc && ipc.floating),
        pinned: !!(ipc && ipc.pinned),
        fullscreen: ipc && typeof ipc.fullscreen === "number" ? ipc.fullscreen : 0,
        monitorId: ipc && typeof ipc.monitor === "number" ? ipc.monitor : -1,
        address: toplevels[i].address,
        toplevel: toplevel
      })
    }

    return DockModel.orderItems(DockModel.buildItems(pinned, windows), root.order)
  }

  readonly property var itemsByKey: {
    var byKey = {}
    for (var i = 0; i < root.items.length; i++) byKey[root.items[i].key] = root.items[i]
    return byKey
  }

  function itemFor(key) {
    return root.itemsByKey[key] || null
  }

  function isFirstUnpinned(index) {
    if (index <= 0 || index >= root.items.length) return false
    return !root.items[index].pinned && !!root.items[index - 1].pinned
  }

  function cycleBackground() {
    var next = DockModel.nextBackground(root.background)
    if (next === "opaque") {
      root.setDockOption("background", "opaque")
      Util.execDetached("omarchy-dock sync-glass")
      return
    }
    var nextPending = Object.assign({}, root._pendingDockOptions || ({}))
    nextPending.background = next
    root._pendingDockOptions = nextPending
    Util.execDetached("omarchy-dock background " + next)
  }

  function cycleWindow(item, step) {
    if (!item || !item.windows || item.windows.length < 2) return
    var current = -1
    for (var i = 0; i < item.windows.length; i++) {
      if (item.windows[i].toplevel && item.windows[i].toplevel.activated) {
        current = i
        break
      }
    }
    var next = DockModel.cycleIndex(current, item.windows.length, step)
    if (next >= 0) root.bringForward(item.windows[next])
  }

  // The dock's slots follow this model rather than the items list itself, so
  // a slot survives a window opening or closing instead of being rebuilt
  // under the pointer, and a reorder moves slots rather than replacing them.
  property alias itemModel: itemModel

  ListModel { id: itemModel }

  onItemsChanged: syncItemModel()

  function shownKeys() {
    return root.items.map(function(item) { return item.key })
  }

  function syncItemModel() {
    var keys = root.items.map(function(item) { return item.key })
    for (var i = 0; i < keys.length; i++) {
      if (i < itemModel.count && itemModel.get(i).key === keys[i]) continue
      var found = -1
      for (var j = i + 1; j < itemModel.count; j++) {
        if (itemModel.get(j).key === keys[i]) { found = j; break }
      }
      if (found >= 0) itemModel.move(found, i, 1)
      else itemModel.insert(i, { key: keys[i] })
    }
    if (itemModel.count > keys.length) itemModel.remove(keys.length, itemModel.count - keys.length)
    root.settleLaunches()
  }

  // An app launched from the dock pulses its dot until a new window of it
  // shows up, a bar panel opens, or ten seconds pass.
  property var launches: ({})
  readonly property int launchTimeout: 10000

  function isLaunching(key) {
    return root.launches[key] !== undefined
  }

  function settleLaunches() {
    var next = {}
    var changed = false
    var now = Date.now()
    for (var key in root.launches) {
      var launch = root.launches[key]
      var item = root.itemsByKey[key]
      var windows = item ? item.windows.length : 0
      if (windows > launch.windows || now - launch.at > root.launchTimeout) changed = true
      else next[key] = launch
    }
    if (changed) root.launches = next
  }

  Timer {
    interval: 1000
    repeat: true
    running: Object.keys(root.launches).length > 0
    onTriggered: root.settleLaunches()
  }

  Connections {
    target: root.shell ? root.shell.bar : null
    ignoreUnknownSignals: true
    function onActivePopoutChanged() {
      if (root.shell.bar.activePopout && Object.keys(root.launches).length > 0) root.launches = ({})
    }
  }

  function entryFor(item) {
    return item ? DesktopEntries.byId(item.key) : null
  }

  function iconFor(item) {
    var entry = entryFor(item)
    var candidates = DockModel.iconCandidates(entry ? entry.icon : "", item ? item.key : "")
    if (root.appLibrary) return root.appLibrary.iconSource(candidates)
    for (var i = 0; i < candidates.length; i++) {
      var themed = Quickshell.iconPath(candidates[i], true)
      if (themed.length > 0) return themed
    }
    return Quickshell.iconPath("application-x-executable", true)
  }

  function launch(item) {
    var entry = entryFor(item)
    if (!entry) return
    var next = Object.assign({}, root.launches)
    next[item.key] = { at: Date.now(), windows: item.windows.length }
    root.launches = next
    root.launchEntry(entry)
  }

  function launchEntry(entry) {
    if (entry && root.appLibrary) root.appLibrary.launch(entry.id, entry.name)
  }

  function activate(item) {
    if (!item) return
    var monitor = Hyprland.focusedMonitor
    var workspaceId = monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1
    var mode = root.appLibrary && typeof root.appLibrary.dockClickMode === "function" ? root.appLibrary.dockClickMode(item.key) : ""
    var index = DockModel.pickClickWindow(mode, item.windows.map(function(window) {
      return { workspaceId: window.workspaceId, minimized: window.minimized, activated: window.toplevel.activated }
    }), workspaceId)
    if (index < 0) {
      root.launch(item)
      return
    }
    root.bringForward(item.windows[index])
  }

  property var pendingNoAnimUnsets: []

  function scheduleNoAnimUnset(address) {
    if (pendingNoAnimUnsets.indexOf(address) < 0)
      pendingNoAnimUnsets = pendingNoAnimUnsets.concat([address])
    noAnimUnsetTimer.restart()
  }

  function flushNoAnimUnsets() {
    noAnimUnsetTimer.stop()
    var addresses = pendingNoAnimUnsets
    pendingNoAnimUnsets = []
    for (var i = 0; i < addresses.length; i++)
      Hyprland.dispatch("hl.dsp.window.set_prop({ prop = \"no_anim\", value = \"unset\", window = \"address:" + addresses[i] + "\" })")
  }

  // If the dock is disabled or reloaded within 400ms of restoring a minimized
  // window, flush pending resets immediately so no_anim isn't left stuck on.
  Component.onDestruction: flushNoAnimUnsets()

  Timer {
    id: noAnimUnsetTimer
    interval: 400
    repeat: false
    onTriggered: root.flushNoAnimUnsets()
  }

  Timer {
    id: toplevelRefreshTimer
    interval: 120
    repeat: false
    onTriggered: Hyprland.refreshToplevels()
  }

  DockWindowActions {
    id: windowActions
    dock: root
  }

  function restartToplevelRefresh() { toplevelRefreshTimer.restart() }
  function bringForward(window) { windowActions.bringForward(window) }
  function validAddress(window) { return windowActions.validAddress(window) }
  function primaryWindow(item) { return windowActions.primaryWindow(item) }
  function togglePinWindow(winData) { windowActions.togglePinWindow(winData) }
  function toggleMaximizeWindow(winData) { windowActions.toggleMaximizeWindow(winData) }
  function minimizeWindow(winData) { windowActions.minimizeWindow(winData) }
  function toggleFloatWindow(winData) { windowActions.toggleFloatWindow(winData) }
  function moveWindowToWorkspace(winData, wsId) { windowActions.moveWindowToWorkspace(winData, wsId) }
  function toggleFullscreenWindow(winData) { windowActions.toggleFullscreenWindow(winData) }
  function centerWindow(winData) { windowActions.centerWindow(winData) }
  function quickTileWindow(winData, action) { windowActions.quickTileWindow(winData, action) }
  function setWindowOpacity(winData, alpha) { windowActions.setWindowOpacity(winData, alpha) }
  function moveWindowToMonitor(winData, monitorName) { windowActions.moveWindowToMonitor(winData, monitorName) }
  function showDesktop() { windowActions.showDesktop() }
  function openOverview() { windowActions.openOverview() }
  function closeWindow(window) { windowActions.closeWindow(window) }
  function quit(item) { windowActions.quit(item) }

  function openApps() {
    appGrid.open()
  }

  readonly property var pinnedKeys: root.pendingPins || DockModel.pinnedIds(root.dockConfig, root.defaultDockConfig)

  function isPinned(key) {
    return root.pinnedKeys.indexOf(key) >= 0
  }

  // Moves an app to a slot in the dock's order, pinning it there; the pins are
  // saved in the new order. The index counts the slots once the app has left
  // its own.
  function placeAt(key, index) {
    if (!key) return
    root.order = DockModel.orderWithKeyAt(root.shownKeys(), key, index)
    var pinned = {}
    root.pinnedKeys.forEach(function(other) { pinned[other] = true })
    pinned[key] = true
    root.savePins(DockModel.pinsInOrder(root.order, pinned, root.pinnedKeys))
  }

  // Persist custom Dash-to-Dock options under .dock in ~/.config/omarchy/shell.json.
  function setDockOption(key, value) {
    var nextPending = Object.assign({}, root._pendingDockOptions || ({}))
    nextPending[key] = value
    root._pendingDockOptions = nextPending

    var next = Object.assign({}, root._userShellConfig || ({}))
    var nextDock = Object.assign({}, next.dock || ({}))
    nextDock[key] = value
    next.dock = nextDock
    root._userShellConfig = next

    var cfgPath = userShellConfigFile.path
    var tmpPath = cfgPath + ".tmp." + Math.floor(Math.random() * 1000000)
    var jqExpr = ".dock = ((.dock // {}) + {($k): $v})"
    var cmd = "(cat " + Util.shellQuote(cfgPath) + " 2>/dev/null || echo '{}') | jq --arg k "
      + Util.shellQuote(key)
      + " --argjson v " + Util.shellQuote(JSON.stringify(value))
      + " " + Util.shellQuote(jqExpr)
      + " > " + Util.shellQuote(tmpPath)
      + " && mv " + Util.shellQuote(tmpPath) + " " + Util.shellQuote(cfgPath)
    Util.execDetached("sh -c " + Util.shellQuote(cmd))
  }

  // A reorder shows at once; the saved config catches up after.
  function savePins(pins) {
    root.pendingPins = pins
    Util.execDetached("omarchy-dock pinned " + pins.map(function(id) { return Util.shellQuote(id) }).join(" "))
  }

  function moveItem(fromIndex, toIndex) {
    if (fromIndex !== toIndex) root.placeAt(root.shownKeys()[fromIndex], toIndex)
  }

  // An app dropped before the slot at index, counted as the slots stand.
  function pinAt(key, index) {
    var from = root.shownKeys().indexOf(key)
    root.placeAt(key, from >= 0 && from < index ? index - 1 : index)
  }

  // Keeping an app in the dock puts it at the end; taking one out leaves it in
  // its slot while it still runs.
  function setPinned(key, pinned) {
    if (!key) return
    if (pinned) {
      root.placeAt(key, root.shownKeys().length)
    } else {
      root.pendingPins = root.pinnedKeys.filter(function(other) { return other !== key })
      Util.execDetached("omarchy-dock unpin " + Util.shellQuote(key))
    }
  }

  DockWorkspaceModes {
    id: workspaceModes
  }

  readonly property var modes: workspaceModes.modes
  function isFloating(workspaceId) { return workspaceModes.isFloating(workspaceId) }
  function readMode(workspaceId, force) { workspaceModes.readMode(workspaceId, force) }
  function refresh() { workspaceModes.refresh() }

  Component.onCompleted: {
    refresh()
    syncItemModel()
    Util.execDetached("omarchy-dock sync-glass")
  }

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      var name = event ? String(event.name) : ""
      if (name === "configreloaded") root.refresh()
      // Hyprland's window and workspace lists do not follow fullscreen on
      // their own.
      else if (name === "fullscreen") {
        Hyprland.refreshWorkspaces()
        Hyprland.refreshToplevels()
      }
      // Keep pinned and floating state fresh for dock menu checkmarks and preview buttons.
      else if (name === "pin" || name === "changefloatingmode") {
        Hyprland.refreshToplevels()
      }
      // Keep dodge modes responsive on events Hyprland actually emits.
      // Hyprland does not emit events for moving or resizing a window within
      // its own workspace (movewindow/movewindowv2 only cover cross-workspace
      // moves), so DockWindow also refreshes toplevels when the pointer nears
      // the dock edge.
      else if ((root.visibility === "dodge" || root.visibility === "dodge-active")
        && (name === "movewindow" || name === "movewindowv2"
          || name === "changefloatingmode" || name === "openwindow" || name === "closewindow"
          || name === "activewindow" || name === "activewindowv2"
          || name === "workspace" || name === "workspacev2"
          || name === "activespecial" || name === "activespecialv2")) {
        if (name === "activespecial" || name === "activespecialv2") Hyprland.refreshMonitors()
        Hyprland.refreshToplevels()
      }
    }
  }

  ShellIpc {
    target: "omarchy.dock"

    // The layout commands call this after changing a workspace's mode.
    function refresh(): void { root.refresh() }
    function apps(): void { appGrid.toggle() }
    function cycleBackground(): void { root.cycleBackground() }
  }

  // An app dragged out of the app grid: the grid holds the pointer and
  // reports where it is, and the dock on that screen shows where it would land.
  function dockOn(screen) {
    var windows = docks.instances
    for (var i = 0; i < windows.length; i++) {
      if (windows[i].screen === screen) return windows[i]
    }
    return null
  }

  function moveExternalDrag(screen, x, y) {
    var windows = docks.instances
    for (var i = 0; i < windows.length; i++) {
      if (windows[i].screen === screen) windows[i].moveExternalDrag(x, y)
      else windows[i].endExternalDrag()
    }
  }

  function dropExternalDrag(screen, x, y, key) {
    var target = root.dockOn(screen)
    if (target) target.dropExternalDrag(x, y, key)
    root.endExternalDrag()
  }

  function endExternalDrag() {
    var windows = docks.instances
    for (var i = 0; i < windows.length; i++) windows[i].endExternalDrag()
  }

  Variants {
    id: docks
    model: Quickshell.screens

    delegate: Component {
      DockWindow {
        required property var modelData

        screen: modelData
        dock: root
      }
    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Component {
      DockMovePreview {
        required property var modelData

        screen: modelData
        showOn: modelData
        dock: root
      }
    }
  }

  AppGrid {
    id: appGrid
    appLibrary: root.appLibrary
    dock: root
  }
}
