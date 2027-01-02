import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "OverviewModel.js" as OverviewModel

// KDE Plasma-style Present Windows / Overview overlay with live ScreencopyView
// thumbnails, instant search filtering, workspace pills, per-card pin/close,
// right-click window menu handoff, and an optional top-left Hot Corner.
Item {
  id: root

  property var shell: null
  property var manifest: null

  property bool opened: false
  property string scope: "all" // "current" | "all"
  property int workspaceFilter: -1 // -1 = none, -2 = minimized, >=1 = workspace id
  property string searchQuery: ""
  property int selectedIndex: 0
  property var allWindows: []
  property var activeScreen: null
  property int activeWorkspaceId: -1
  property double lastHotCornerAt: 0

  property var _userShellConfig: ({})
  property var _pendingHotCorner: null
  readonly property bool hotCornerEnabled: {
    if (root._pendingHotCorner !== null) return root._pendingHotCorner
    var ov = root._userShellConfig && root._userShellConfig.overview ? root._userShellConfig.overview : null
    if (ov && typeof ov.hotCorner === "boolean") return ov.hotCorner
    return true
  }

  readonly property var visibleWindows: OverviewModel.filterWindows(
    root.allWindows, root.scope, root.activeWorkspaceId, root.workspaceFilter, root.searchQuery
  )
  readonly property var tabInfo: OverviewModel.workspaceTabs(root.allWindows)
  readonly property var gridMetrics: OverviewModel.computeGrid(
    root.visibleWindows.length,
    root.activeScreen ? root.activeScreen.width : 1920,
    root.activeScreen ? root.activeScreen.height : 1080
  )

  onVisibleWindowsChanged: {
    if (selectedIndex >= visibleWindows.length) {
      selectedIndex = Math.max(0, visibleWindows.length - 1)
    }
  }

  Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  FileView {
    id: userShellConfigFile
    path: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/omarchy/shell.json"
    watchChanges: true
    printErrors: false
    onLoaded: {
      try {
        root._userShellConfig = JSON.parse(text())
        root._pendingHotCorner = null
      } catch (e) {
        root._userShellConfig = ({})
      }
    }
    onLoadFailed: root._userShellConfig = ({})
    onFileChanged: reload()
  }

  function setHotCorner(enabled) {
    var val = !!enabled
    root._pendingHotCorner = val
    var cfgPath = userShellConfigFile.path
    var tmpPath = cfgPath + ".tmp." + Math.floor(Math.random() * 1000000)
    var jqExpr = ".overview = ((.overview // {}) + {hotCorner: $v})"
    var cmd = "(cat " + Util.shellQuote(cfgPath) + " 2>/dev/null || echo '{}') | jq --argjson v "
      + (val ? "true" : "false")
      + " " + Util.shellQuote(jqExpr)
      + " > " + Util.shellQuote(tmpPath)
      + " && mv " + Util.shellQuote(tmpPath) + " " + Util.shellQuote(cfgPath)
    Util.execDetached("sh -c " + Util.shellQuote(cmd))
  }

  function normalizeAddr(raw) {
    var s = String(raw || "").trim().toLowerCase()
    if (!s) return ""
    return s.indexOf("0x") === 0 ? s : ("0x" + s)
  }

  function focusedScreenObject() {
    var mon = Hyprland.focusedMonitor
    var monName = mon && mon.name ? String(mon.name) : ""
    var screens = Quickshell.screens
    if (monName) {
      for (var i = 0; i < screens.length; i++) {
        if (String(screens[i].name) === monName) return screens[i]
      }
    }
    return screens.length > 0 ? screens[0] : null
  }

  function buildToplevelMap() {
    var map = ({})
    var vals = Hyprland.toplevels.values
    for (var i = 0; i < vals.length; i++) {
      var tl = vals[i]
      var addr = normalizeAddr(tl && tl.address)
      if (addr) map[addr] = tl
    }
    return map
  }

  function iconForClass(appClass) {
    var cls = String(appClass || "").trim()
    if (cls) {
      var entry = DesktopEntries.heuristicLookup(cls)
      if (entry && entry.icon) {
        var resolved = Quickshell.iconPath(entry.icon, true)
        if (resolved) return resolved
      }
      var direct = Quickshell.iconPath(cls, true)
      if (direct) return direct
      var lower = Quickshell.iconPath(cls.toLowerCase(), true)
      if (lower) return lower
    }
    return Quickshell.iconPath("application-x-executable", true)
  }

  function displayNameFor(entry) {
    var title = String(entry.title || "").trim()
    if (title) return title
    var cls = String(entry.appClass || "").trim()
    return cls || "Window"
  }

  function openWithScope(newScope) {
    scope = newScope === "current" ? "current" : "all"
    workspaceFilter = -1
    searchQuery = ""
    selectedIndex = 0
    activeScreen = focusedScreenObject()
    var mon = Hyprland.focusedMonitor
    activeWorkspaceId = mon && mon.activeWorkspace ? mon.activeWorkspace.id : -1
    refreshClients()
  }

  function refreshClients() {
    clientsProc.buf = ""
    clientsProc.running = false
    clientsProc.running = true
  }

  function handleClientsLoaded(rawJson) {
    var parsed = []
    try {
      parsed = JSON.parse(rawJson || "[]")
    } catch (e) {
      parsed = []
    }

    var tlMap = buildToplevelMap()
    var list = []
    for (var i = 0; i < parsed.length; i++) {
      var c = parsed[i]
      if (!c || !c.mapped) continue
      var ws = c.workspace || {}
      var wsName = String(ws.name || "")
      var wsId = typeof ws.id === "number" ? ws.id : -1
      var isMinimized = wsName === "special:minimized"
      var isSpecial = !isMinimized && wsName.indexOf("special:") === 0
      var specialName = isSpecial ? wsName.slice("special:".length) : ""
      if (!isMinimized && !isSpecial && wsId < 1) continue
      var cls = String(c.class || "")
      var title = String(c.title || "")
      if (!cls && !title) continue
      var addr = normalizeAddr(c.address)
      if (!addr) continue
      var tl = tlMap[addr] || null
      list.push({
        address: addr,
        appClass: cls,
        title: title,
        workspaceId: wsId,
        workspaceName: wsName,
        minimized: isMinimized,
        special: isSpecial,
        specialName: specialName,
        floating: !!c.floating,
        pinned: !!c.pinned,
        focusHistoryID: typeof c.focusHistoryID === "number" ? c.focusHistoryID : 999999,
        tags: Array.isArray(c.tags) ? c.tags : [],
        toplevel: tl ? tl.wayland : null,
        iconSource: iconForClass(cls)
      })
    }

    list.sort(function(a, b) {
      return a.focusHistoryID - b.focusHistoryID
    })

    allWindows = list
    opened = true
    Qt.callLater(function() {
      headerBar.focusSearch()
    })
  }

  function close() {
    opened = false
    searchQuery = ""
    workspaceFilter = -1
  }

  function activateEntry(entry) {
    if (!entry || !entry.address) {
      close()
      return
    }
    var addr = entry.address
    var target = "window = \"address:" + addr + "\""
    close()

    if (entry.minimized) {
      var mon = Hyprland.focusedMonitor
      var wsId = mon && mon.activeWorkspace ? mon.activeWorkspace.id : -1
      if (wsId >= 1) {
        var tags = entry.tags || []
        for (var i = 0; i < tags.length; i++) {
          var t = String(tags[i] || "").replace(/\*$/, "")
          if (/^omarchy-minimized-from-[0-9]+$/.test(t) || /^kde-show-desktop-ws-[0-9]+$/.test(t)) {
            Hyprland.dispatch("hl.dsp.window.tag({ tag = \"-" + t + "\", " + target + " })")
          }
        }
        Hyprland.dispatch("hl.dsp.window.move({ workspace = \"" + wsId + "\", " + target + " })")
      }
    }

    if (entry.special && entry.specialName) {
      var safeSpecial = String(entry.specialName).replace(/[^a-zA-Z0-9_-]/g, "")
      if (safeSpecial) {
        Hyprland.dispatch("function() if _G.omarchy_allow_dropdown then _G.omarchy_allow_dropdown('" + safeSpecial + "') end; local ws = hl.get_workspace('special:" + safeSpecial + "'); if not (ws and ws.visible) then hl.dispatch(hl.dsp.workspace.toggle_special('" + safeSpecial + "')) end end")
      }
    }

    Hyprland.dispatch("hl.dsp.focus({ " + target + " })")
    if (entry.floating) {
      Hyprland.dispatch("hl.dsp.window.alter_zorder({ mode = \"top\", " + target + " })")
    }
  }

  function closeEntry(entry) {
    if (!entry || !entry.address) return
    var addr = entry.address
    Hyprland.dispatch("hl.dsp.window.close({ window = \"address:" + addr + "\" })")
    allWindows = allWindows.filter(function(w) { return w.address !== addr })
    refreshTimer.restart()
  }

  function pinEntry(entry) {
    if (!entry || !entry.address) return
    var addr = entry.address
    var pinCmd = 'if [ -x "$HOME/.local/bin/kde-pin" ]; then "$HOME/.local/bin/kde-pin" "$1"; else hyprctl dispatch "hl.dsp.window.float({ action = \\"on\\", window = \\"address:$1\\" })" >/dev/null; hyprctl dispatch "hl.dsp.window.pin({ window = \\"address:$1\\" })" >/dev/null; fi'
    Util.execDetached("sh -c " + Util.shellQuote(pinCmd) + " _ " + Util.shellQuote(addr))
    allWindows = allWindows.map(function(w) {
      if (w.address !== addr) return w
      return Object.assign({}, w, { pinned: !w.pinned, floating: true })
    })
    refreshTimer.restart()
  }

  function openWindowMenuFor(entry) {
    if (!entry || !entry.address) return
    var addr = entry.address
    close()
    Util.execDetached("omarchy-shell -q mateus.windowmenu openFor " + Util.shellQuote(addr))
  }

  function screenHasFullscreen(screenObj) {
    var mon = screenObj ? Hyprland.monitorFor(screenObj) : null
    var wsId = mon && mon.activeWorkspace ? mon.activeWorkspace.id : -1
    if (wsId < 1) return false
    var vals = Hyprland.toplevels.values
    for (var i = 0; i < vals.length; i++) {
      var tl = vals[i]
      if (!tl.workspace || tl.workspace.id !== wsId) continue
      var ipc = tl.lastIpcObject
      if (ipc && ipc.fullscreen >= 2) return true
    }
    return false
  }

  Timer {
    id: refreshTimer
    interval: 180
    repeat: false
    onTriggered: if (root.opened) root.refreshClients()
  }

  Process {
    id: clientsProc
    property string buf: ""
    command: ["hyprctl", "clients", "-j"]
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) { clientsProc.buf += chunk }
    }
    onExited: function(code) {
      var out = clientsProc.buf
      clientsProc.buf = ""
      if (code === 0) root.handleClientsLoaded(out)
      else root.close()
    }
  }

  ShellIpc {
    target: "mateus.overview"

    function toggle(): void {
      if (root.opened) root.close()
      else root.openWithScope("all")
    }
    function toggleCurrent(): void {
      if (root.opened) root.close()
      else root.openWithScope("current")
    }
    function toggleAll(): void {
      if (root.opened) root.close()
      else root.openWithScope("all")
    }
    function open(): void { root.openWithScope("all") }
    function close(): void { root.close() }
    function toggleHotCorner(): void { root.setHotCorner(!root.hotCornerEnabled) }
  }

  // Top-left Hot Corner trigger per monitor (enabled by default, skipped over fullscreen windows).
  Variants {
    model: Quickshell.screens

    delegate: Component {
      PanelWindow {
        id: cornerWin
        required property var modelData

        readonly property bool fs: root.screenHasFullscreen(modelData)

        screen: modelData
        visible: root.hotCornerEnabled && !root.opened && !fs
        color: "transparent"
        anchors { top: true; left: true }
        implicitWidth: Style.space(6)
        implicitHeight: Style.space(6)
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "mateus-overview-hotcorner"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        Rectangle {
          anchors.fill: parent
          radius: width / 2
          color: Commons.Color.accent
          opacity: dwellTimer.running ? 0.65 : 0
          Behavior on opacity { NumberAnimation { duration: Style.duration(100) } }
        }

        HoverHandler {
          id: cornerHover
          onHoveredChanged: {
            if (hovered) {
              dwellTimer.restart()
            } else {
              dwellTimer.stop()
            }
          }
        }

        Timer {
          id: dwellTimer
          interval: 120
          repeat: false
          onTriggered: {
            if (!cornerHover.hovered || root.opened || cornerWin.fs) return
            var now = Date.now()
            if (now - root.lastHotCornerAt < 600) return
            root.lastHotCornerAt = now
            root.openWithScope("all")
          }
        }
      }
    }
  }

  // Fullscreen Overview overlay.
  PanelWindow {
    id: overlay
    visible: root.opened
    screen: root.activeScreen
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "mateus-overview"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Rectangle {
      anchors.fill: parent
      color: Commons.Color.menu.scrim
      opacity: root.opened ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: root.close()
      }
    }

    Item {
      id: contentRoot
      anchors.fill: parent
      anchors.topMargin: Style.space(34)
      anchors.bottomMargin: Style.space(58)
      anchors.leftMargin: Style.space(28)
      anchors.rightMargin: Style.space(28)
      opacity: root.opened ? 1 : 0
      scale: root.opened ? 1 : 0.97

      Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
      Behavior on scale { NumberAnimation { duration: Style.duration(160); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }

      OverviewHeaderBar {
        id: headerBar
        overviewRoot: root
        strings: strings
      }

      // Main window grid area
      Flickable {
        id: gridScroll
        anchors.top: headerBar.bottom
        anchors.topMargin: Style.space(18)
        anchors.bottom: hintLabel.top
        anchors.bottomMargin: Style.space(12)
        anchors.left: parent.left
        anchors.right: parent.right
        contentWidth: width
        contentHeight: Math.max(height, grid.implicitHeight)
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Text {
          anchors.centerIn: parent
          visible: root.visibleWindows.length === 0
          textFormat: Text.PlainText
          text: strings.t("noWindows")
          color: Util.alpha(Commons.Color.menu.text, 0.7)
          font.family: Style.font.family
          font.pixelSize: Style.font.subtitle
        }

        Grid {
          id: grid
          anchors.horizontalCenter: parent.horizontalCenter
          y: Math.max(0, Math.round((gridScroll.height - implicitHeight) / 2))
          columns: root.gridMetrics.columns
          spacing: root.gridMetrics.spacing

          Repeater {
            model: root.visibleWindows

            delegate: OverviewWindowCard {
              overviewRoot: root
              strings: strings
            }
          }
        }
      }

      Text {
        id: hintLabel
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        textFormat: Text.PlainText
        text: strings.t("hint")
        color: Util.alpha(Commons.Color.menu.text, 0.6)
        font.family: Style.font.family
        font.pixelSize: Math.max(10, Style.font.caption)
      }
    }
  }
}
