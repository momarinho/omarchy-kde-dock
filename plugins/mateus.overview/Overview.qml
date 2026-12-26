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
      searchInput.forceActiveFocus()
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
        Hyprland.dispatch("function() local ws = hl.get_workspace('special:" + safeSpecial + "'); if not (ws and ws.visible) then hl.dispatch(hl.dsp.workspace.toggle_special('" + safeSpecial + "')) end end")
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

      // Top header bar: scope pills + instant search + Hot Corner toggle.
      BorderSurface {
        id: headerBar
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width, Style.space(980))
        height: headerRow.implicitHeight + padding * 2
        radius: Style.cornerRadius
        color: Util.alpha(Commons.Color.menu.background, 0.92)
        borderSpec: Border.surfaceSpec("menu", "border", Commons.Color.menu.border, Style.normalBorderWidth)
        padding: Style.spacing.sm

        MouseArea {
          anchors.fill: parent
          onClicked: function(event) { event.accepted = true }
        }

        Column {
          id: headerRow
          x: headerBar.contentLeftInset
          y: headerBar.contentTopInset
          width: headerBar.width - headerBar.contentLeftInset - headerBar.contentRightInset
          spacing: Style.spacing.xs

          Row {
            width: parent.width
            spacing: Style.spacing.sm

            // Scope toggle pills
            Row {
              spacing: Style.spacing.xxs

              Rectangle {
                radius: Math.max(4, Style.cornerRadius - 2)
                color: root.scope === "current" && root.workspaceFilter === -1
                  ? Commons.Color.accent
                  : Util.alpha(Commons.Color.menu.text, 0.08)
                implicitWidth: scopeCurText.implicitWidth + Style.space(18)
                implicitHeight: Style.space(30)

                Text {
                  id: scopeCurText
                  anchors.centerIn: parent
                  textFormat: Text.PlainText
                  text: strings.t("scopeCurrent")
                  color: root.scope === "current" && root.workspaceFilter === -1
                    ? Commons.Color.background
                    : Commons.Color.menu.text
                  font.family: Style.font.family
                  font.pixelSize: Style.font.body
                  font.bold: root.scope === "current" && root.workspaceFilter === -1
                }

                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    root.scope = "current"
                    root.workspaceFilter = -1
                    root.selectedIndex = 0
                  }
                }
              }

              Rectangle {
                radius: Math.max(4, Style.cornerRadius - 2)
                color: root.scope === "all" && root.workspaceFilter === -1
                  ? Commons.Color.accent
                  : Util.alpha(Commons.Color.menu.text, 0.08)
                implicitWidth: scopeAllText.implicitWidth + Style.space(18)
                implicitHeight: Style.space(30)

                Text {
                  id: scopeAllText
                  anchors.centerIn: parent
                  textFormat: Text.PlainText
                  text: strings.t("scopeAll") + " (" + root.allWindows.length + ")"
                  color: root.scope === "all" && root.workspaceFilter === -1
                    ? Commons.Color.background
                    : Commons.Color.menu.text
                  font.family: Style.font.family
                  font.pixelSize: Style.font.body
                  font.bold: root.scope === "all" && root.workspaceFilter === -1
                }

                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    root.scope = "all"
                    root.workspaceFilter = -1
                    root.selectedIndex = 0
                  }
                }
              }
            }

            // Instant search box
            Rectangle {
              id: searchBox
              width: Math.max(Style.space(160), parent.width - scopeAllText.implicitWidth - scopeCurText.implicitWidth - hotCornerChip.width - Style.space(66))
              height: Style.space(30)
              radius: Math.max(4, Style.cornerRadius - 2)
              color: Util.alpha(Commons.Color.background, 0.72)
              border.width: 1
              border.color: searchInput.activeFocus
                ? Commons.Color.accent
                : Util.alpha(Commons.Color.menu.border, 0.5)

              Text {
                anchors.left: parent.left
                anchors.leftMargin: Style.spacing.sm
                anchors.verticalCenter: parent.verticalCenter
                visible: root.searchQuery.length === 0
                textFormat: Text.PlainText
                text: strings.t("searchPlaceholder")
                color: Util.alpha(Commons.Color.menu.text, 0.45)
                font.family: Style.font.family
                font.pixelSize: Style.font.body
              }

              TextInput {
                id: searchInput
                anchors.left: parent.left
                anchors.leftMargin: Style.spacing.sm
                anchors.right: clearSearchBtn.left
                anchors.rightMargin: Style.spacing.xs
                anchors.verticalCenter: parent.verticalCenter
                color: Commons.Color.menu.text
                selectionColor: Util.alpha(Commons.Color.accent, 0.4)
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                clip: true
                text: root.searchQuery
                onTextEdited: {
                  root.searchQuery = text
                  root.selectedIndex = 0
                }

                Keys.onPressed: function(event) {
                  var list = root.visibleWindows
                  var cols = Math.max(1, root.gridMetrics.columns)
                  if (event.key === Qt.Key_Escape) {
                    event.accepted = true
                    if (root.searchQuery.length > 0) {
                      root.searchQuery = ""
                    } else {
                      root.close()
                    }
                  } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    event.accepted = true
                    if (list.length > 0) root.activateEntry(list[root.selectedIndex])
                  } else if (event.key === Qt.Key_Tab && list.length > 0) {
                    event.accepted = true
                    root.selectedIndex = (root.selectedIndex + 1) % list.length
                  } else if (event.key === Qt.Key_Backtab && list.length > 0) {
                    event.accepted = true
                    root.selectedIndex = (root.selectedIndex - 1 + list.length) % list.length
                  } else if (event.key === Qt.Key_Right && root.searchQuery.length === 0 && list.length > 0) {
                    event.accepted = true
                    root.selectedIndex = (root.selectedIndex + 1) % list.length
                  } else if (event.key === Qt.Key_Left && root.searchQuery.length === 0 && list.length > 0) {
                    event.accepted = true
                    root.selectedIndex = (root.selectedIndex - 1 + list.length) % list.length
                  } else if (event.key === Qt.Key_Down && list.length > 0) {
                    event.accepted = true
                    root.selectedIndex = Math.min(list.length - 1, root.selectedIndex + cols)
                  } else if (event.key === Qt.Key_Up && list.length > 0) {
                    event.accepted = true
                    root.selectedIndex = Math.max(0, root.selectedIndex - cols)
                  } else if (event.key === Qt.Key_Delete && root.searchQuery.length === 0 && list.length > 0) {
                    event.accepted = true
                    root.closeEntry(list[root.selectedIndex])
                  }
                }
              }

              Rectangle {
                id: clearSearchBtn
                anchors.right: parent.right
                anchors.rightMargin: Style.spacing.xxs
                anchors.verticalCenter: parent.verticalCenter
                width: Style.space(22)
                height: Style.space(22)
                radius: width / 2
                visible: root.searchQuery.length > 0
                color: clearMouse.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.16) : "transparent"

                Text {
                  anchors.centerIn: parent
                  textFormat: Text.PlainText
                  text: "×"
                  color: Commons.Color.menu.text
                  font.family: Style.font.family
                  font.pixelSize: Style.font.body
                }

                MouseArea {
                  id: clearMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    root.searchQuery = ""
                    searchInput.forceActiveFocus()
                  }
                }
              }
            }

            // Hot Corner toggle chip
            Rectangle {
              id: hotCornerChip
              radius: Math.max(4, Style.cornerRadius - 2)
              color: root.hotCornerEnabled
                ? Util.alpha(Commons.Color.accent, 0.2)
                : Util.alpha(Commons.Color.menu.text, 0.08)
              border.width: 1
              border.color: root.hotCornerEnabled
                ? Commons.Color.accent
                : Util.alpha(Commons.Color.menu.border, 0.4)
              width: hotCornerLabel.implicitWidth + Style.space(18)
              height: Style.space(30)

              Text {
                id: hotCornerLabel
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: root.hotCornerEnabled ? strings.t("hotCornerOn") : strings.t("hotCornerOff")
                color: root.hotCornerEnabled ? Commons.Color.accent : Util.alpha(Commons.Color.menu.text, 0.75)
                font.family: Style.font.family
                font.pixelSize: Math.max(10, Style.font.caption)
                font.bold: root.hotCornerEnabled
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.setHotCorner(!root.hotCornerEnabled)
              }
            }
          }

          // Workspace filter pills when there are multiple workspaces or minimized windows.
          Flow {
            width: parent.width
            spacing: Style.spacing.xxs
            visible: root.tabInfo.workspaces.length > 1 || root.tabInfo.hasMinimized

            Repeater {
              model: root.tabInfo.workspaces

              delegate: Rectangle {
                required property int modelData
                readonly property bool active: root.workspaceFilter === modelData

                radius: Math.max(3, Style.cornerRadius - 3)
                color: active ? Util.alpha(Commons.Color.accent, 0.28) : Util.alpha(Commons.Color.menu.text, 0.07)
                border.width: 1
                border.color: active ? Commons.Color.accent : "transparent"
                implicitWidth: wsPillText.implicitWidth + Style.space(14)
                implicitHeight: Style.space(24)

                Text {
                  id: wsPillText
                  anchors.centerIn: parent
                  textFormat: Text.PlainText
                  text: strings.t("workspace").arg(String(modelData))
                  color: active ? Commons.Color.accent : Commons.Color.menu.text
                  font.family: Style.font.family
                  font.pixelSize: Math.max(10, Style.font.caption)
                }

                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    root.scope = "all"
                    root.workspaceFilter = active ? -1 : modelData
                    root.selectedIndex = 0
                  }
                }
              }
            }

            Rectangle {
              id: minPill
              visible: root.tabInfo.hasMinimized
              readonly property bool active: root.workspaceFilter === -2

              radius: Math.max(3, Style.cornerRadius - 3)
              color: minPill.active ? Util.alpha(Commons.Color.accent, 0.28) : Util.alpha(Commons.Color.menu.text, 0.07)
              border.width: 1
              border.color: minPill.active ? Commons.Color.accent : "transparent"
              implicitWidth: minPillText.implicitWidth + Style.space(14)
              implicitHeight: Style.space(24)

              Text {
                id: minPillText
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: strings.t("minimized")
                color: minPill.active ? Commons.Color.accent : Commons.Color.menu.text
                font.family: Style.font.family
                font.pixelSize: Math.max(10, Style.font.caption)
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  root.scope = "all"
                  root.workspaceFilter = minPill.active ? -1 : -2
                  root.selectedIndex = 0
                }
              }
            }
          }
        }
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

            delegate: Rectangle {
              id: card
              required property var modelData
              required property int index

              readonly property bool selected: index === root.selectedIndex
              readonly property bool cardHovered: cardMouse.containsMouse || pinMouse.containsMouse || closeMouse.containsMouse

              width: root.gridMetrics.cardWidth
              height: root.gridMetrics.thumbHeight + Style.space(52)
              radius: Style.cornerRadius
              color: selected
                ? Util.alpha(Commons.Color.accent, 0.14)
                : (cardHovered ? Util.alpha(Commons.Color.menu.background, 0.95) : Util.alpha(Commons.Color.menu.background, 0.85))
              border.width: selected || cardHovered ? 2 : 1
              border.color: selected
                ? Commons.Color.accent
                : (cardHovered ? Util.alpha(Commons.Color.accent, 0.75) : Util.alpha(Commons.Color.menu.border, 0.45))

              MouseArea {
                id: cardMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                onEntered: root.selectedIndex = card.index
                onClicked: function(event) {
                  event.accepted = true
                  if (event.button === Qt.MiddleButton) {
                    root.closeEntry(card.modelData)
                  } else if (event.button === Qt.RightButton) {
                    root.openWindowMenuFor(card.modelData)
                  } else {
                    root.activateEntry(card.modelData)
                  }
                }
              }

              Column {
                anchors.fill: parent
                anchors.margins: Style.space(8)
                spacing: Style.space(6)

                // Thumbnail container
                Rectangle {
                  id: thumbBox
                  width: parent.width
                  height: root.gridMetrics.thumbHeight
                  radius: Math.max(3, Style.cornerRadius - 3)
                  color: Util.alpha(Commons.Color.background, 0.85)
                  clip: true

                  ScreencopyView {
                    id: capture
                    readonly property real srcW: sourceSize.width > 0 ? sourceSize.width : thumbBox.width
                    readonly property real srcH: sourceSize.height > 0 ? sourceSize.height : thumbBox.height
                    readonly property real fitScale: Math.min(thumbBox.width / srcW, thumbBox.height / srcH)

                    width: Math.round(srcW * fitScale)
                    height: Math.round(srcH * fitScale)
                    anchors.centerIn: parent
                    captureSource: root.opened && card.modelData && !card.modelData.minimized ? card.modelData.toplevel : null
                    live: false
                    paintCursor: false
                    constraintSize: Qt.size(thumbBox.width, thumbBox.height)
                    visible: hasContent
                  }

                  Column {
                    anchors.centerIn: parent
                    spacing: Style.space(6)
                    visible: !capture.hasContent

                    Image {
                      anchors.horizontalCenter: parent.horizontalCenter
                      width: Style.space(42)
                      height: Style.space(42)
                      source: card.modelData.iconSource || ""
                      fillMode: Image.PreserveAspectFit
                      asynchronous: true
                      smooth: true
                      mipmap: true
                      opacity: card.modelData.minimized ? 0.65 : 0.9
                    }

                    Text {
                      anchors.horizontalCenter: parent.horizontalCenter
                      textFormat: Text.PlainText
                      visible: card.modelData.minimized || card.modelData.special
                      text: card.modelData.minimized
                        ? strings.t("minimized")
                        : strings.t("dropdown").arg(String(card.modelData.specialName))
                      color: Util.alpha(Commons.Color.menu.text, 0.72)
                      font.family: Style.font.family
                      font.pixelSize: Math.max(10, Style.font.caption)
                    }
                  }

                  // Top-left badge (workspace / minimized / dropdown)
                  Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.margins: Style.space(6)
                    radius: Math.max(2, Style.cornerRadius - 5)
                    color: Util.alpha(Commons.Color.background, 0.82)
                    border.width: 1
                    border.color: Util.alpha((card.modelData.minimized || card.modelData.special || card.modelData.pinned) ? Commons.Color.accent : Commons.Color.menu.border, 0.5)
                    implicitWidth: badgeText.implicitWidth + Style.space(10)
                    implicitHeight: badgeText.implicitHeight + Style.space(4)

                    Text {
                      id: badgeText
                      anchors.centerIn: parent
                      textFormat: Text.PlainText
                      text: card.modelData.minimized
                        ? strings.t("minimized")
                        : (card.modelData.special
                          ? strings.t("dropdown").arg(String(card.modelData.specialName))
                          : strings.t("workspace").arg(String(card.modelData.workspaceId)))
                      color: Commons.Color.menu.text
                      font.family: Style.font.family
                      font.pixelSize: Math.max(9, Style.font.caption - 1)
                    }
                  }

                  // Top-right action buttons: Pin (▲) and Close (×)
                  Row {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: Style.space(6)
                    spacing: Style.space(4)

                    Rectangle {
                      width: Style.space(22)
                      height: Style.space(22)
                      radius: width / 2
                      opacity: card.modelData.pinned ? 1 : (card.cardHovered ? 0.92 : 0.4)
                      color: pinMouse.containsMouse
                        ? Util.alpha(Commons.Color.menu.text, 0.24)
                        : Util.alpha(Commons.Color.background, 0.78)
                      Behavior on opacity { NumberAnimation { duration: Style.duration(100) } }

                      Text {
                        anchors.centerIn: parent
                        textFormat: Text.PlainText
                        text: "▲"
                        color: card.modelData.pinned ? Commons.Color.accent : Commons.Color.menu.text
                        font.family: Style.font.family
                        font.pixelSize: Style.space(10)
                      }

                      MouseArea {
                        id: pinMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: function(event) {
                          event.accepted = true
                          root.pinEntry(card.modelData)
                        }
                      }
                    }

                    Rectangle {
                      width: Style.space(22)
                      height: Style.space(22)
                      radius: width / 2
                      opacity: card.cardHovered ? 0.95 : 0.4
                      color: closeMouse.containsMouse
                        ? Util.alpha(Commons.Color.urgent || "#e05a5a", 0.9)
                        : Util.alpha(Commons.Color.background, 0.78)
                      Behavior on opacity { NumberAnimation { duration: Style.duration(100) } }

                      Text {
                        anchors.centerIn: parent
                        textFormat: Text.PlainText
                        text: "×"
                        color: Commons.Color.menu.text
                        font.family: Style.font.family
                        font.pixelSize: Style.space(14)
                      }

                      MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: function(event) {
                          event.accepted = true
                          root.closeEntry(card.modelData)
                        }
                      }
                    }
                  }
                }

                // Footer: app icon + title
                Row {
                  width: parent.width
                  height: Style.space(24)
                  spacing: Style.space(8)

                  Image {
                    width: Style.space(18)
                    height: Style.space(18)
                    anchors.verticalCenter: parent.verticalCenter
                    source: card.modelData.iconSource || ""
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    smooth: true
                    mipmap: true
                  }

                  Text {
                    width: parent.width - Style.space(26)
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.PlainText
                    text: root.displayNameFor(card.modelData)
                    elide: Text.ElideRight
                    color: Commons.Color.menu.text
                    font.family: Style.font.family
                    font.pixelSize: Style.font.body
                    font.bold: card.selected
                  }
                }
              }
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
