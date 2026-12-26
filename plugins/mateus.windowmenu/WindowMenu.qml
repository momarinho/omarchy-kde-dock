import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// KDE-style window operations popup menu anchored to the target window's
// titlebar (summoned via the titlebar ⋮ button, Overview right-click, or IPC).
// Zero idle timers or processes run when closed.
Item {
  id: root

  property var shell: null
  property var manifest: null

  property bool opened: false
  property string requestedAddress: ""
  property bool anchorRight: false
  property var targetWindow: null
  property var monitors: []
  property var workspaces: []
  property var activeScreen: null
  property real anchorX: 16
  property real anchorY: 40
  property string openSubmenu: ""
  property int selectedIndex: 0
  property int submenuIndex: 0

  readonly property var opacityPresets: [1.0, 0.9, 0.8, 0.7]

  Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  readonly property var mainItems: {
    var w = root.targetWindow
    if (!w) return []
    var items = [
      { id: "keepAbove", text: strings.t("keepAbove"), checked: !!w.pinned, submenu: false },
      { id: "maximize", text: strings.t("maximize"), checked: false, submenu: false },
      { id: "fullscreen", text: strings.t("fullscreen"), checked: (w.fullscreen || 0) >= 2, submenu: false },
      { id: "minimize", text: strings.t("minimize"), checked: false, submenu: false, visible: !w.minimized },
      { id: "floating", text: strings.t("floating"), checked: !!w.floating, submenu: false },
      { id: "center", text: strings.t("centerWindow"), checked: false, submenu: false },
      { id: "quickTile", text: strings.t("quickTile"), checked: false, submenu: true },
      { id: "opacity", text: strings.t("opacity"), checked: false, submenu: true },
      { id: "workspace", text: strings.t("moveToWorkspace"), checked: false, submenu: true }
    ]
    if (root.monitors.length > 1) {
      items.push({ id: "monitor", text: strings.t("moveToMonitor"), checked: false, submenu: true })
    }
    items.push({ id: "sep", separator: true })
    items.push({ id: "close", text: strings.t("closeWindow"), checked: false, submenu: false })
    return items.filter(function(it) { return it.visible !== false })
  }

  readonly property var submenuItems: {
    var kind = root.openSubmenu
    if (kind === "quickTile") {
      return [
        { action: "snap-left", text: strings.t("tileLeft"), checked: false },
        { action: "snap-right", text: strings.t("tileRight"), checked: false },
        { action: "snap-top_left", text: strings.t("tileTopLeft"), checked: false },
        { action: "snap-bottom_left", text: strings.t("tileBottomLeft"), checked: false },
        { action: "snap-top_right", text: strings.t("tileTopRight"), checked: false },
        { action: "snap-bottom_right", text: strings.t("tileBottomRight"), checked: false },
        { action: "snap-max", text: strings.t("tileMax"), checked: false },
        { action: "down", text: strings.t("tileRestore"), checked: false }
      ]
    }
    if (kind === "opacity") {
      return root.opacityPresets.map(function(val) {
        return { action: val, text: Math.round(val * 100) + "%", checked: false }
      })
    }
    if (kind === "workspace") {
      var cur = root.targetWindow && root.targetWindow.workspaceId >= 1 ? root.targetWindow.workspaceId : 1
      var block = Math.floor((cur - 1) / 10)
      var blockStart = block * 10 + 1
      var blockEnd = block * 10 + 10
      var seen = ({})
      var out = []
      for (var slot = 1; slot <= 5; slot++) {
        var baseId = block * 10 + slot
        seen[baseId] = true
        out.push({ id: baseId, label: String(slot) })
      }
      for (var i = 0; i < root.workspaces.length; i++) {
        var wid = Number(root.workspaces[i])
        if (isFinite(wid) && Math.floor(wid) === wid && wid >= blockStart && wid <= blockEnd && !seen[wid]) {
          seen[wid] = true
          out.push({ id: wid, label: String(wid - block * 10) })
        }
      }
      out.sort(function(a, b) { return a.id - b.id })
      return out.map(function(entry) {
        return {
          action: entry.id,
          text: strings.t("workspaceN").arg(entry.label),
          checked: cur === entry.id
        }
      })
    }
    if (kind === "monitor") {
      var curMon = root.targetWindow ? root.targetWindow.monitorId : -1
      return root.monitors.map(function(m) {
        return {
          action: String(m.name || ""),
          text: String(m.name || ""),
          checked: curMon === m.id
        }
      })
    }
    return []
  }

  function normalizeAddr(raw) {
    var s = String(raw || "").trim().toLowerCase()
    if (!s) return ""
    if (s.indexOf("address:") === 0) s = s.slice("address:".length)
    if (!s) return ""
    return s.indexOf("0x") === 0 ? s : ("0x" + s)
  }

  function screenForMonitor(monName) {
    var screens = Quickshell.screens
    if (monName) {
      for (var i = 0; i < screens.length; i++) {
        if (String(screens[i].name) === String(monName)) return screens[i]
      }
    }
    return screens.length > 0 ? screens[0] : null
  }

  function loadAndOpen(address, fromTitlebar) {
    requestedAddress = normalizeAddr(address)
    anchorRight = !!fromTitlebar
    openSubmenu = ""
    selectedIndex = 0
    submenuIndex = 0
    stateProc.buf = ""
    stateProc.running = false
    stateProc.command = [
      "bash", "-c",
      'ADDR="$1"; ' +
      'CLIENTS="$(hyprctl clients -j 2>/dev/null || echo "[]")"; ' +
      'ACTIVE="$(hyprctl activewindow -j 2>/dev/null || echo "{}")"; ' +
      'MONS="$(hyprctl monitors -j 2>/dev/null || echo "[]")"; ' +
      'WS="$(hyprctl workspaces -j 2>/dev/null || echo "[]")"; ' +
      'CUR="$(hyprctl cursorpos 2>/dev/null || echo "0, 0")"; ' +
      'jq -cn --arg addr "$ADDR" --arg cur "$CUR" --argjson clients "$CLIENTS" --argjson active "$ACTIVE" --argjson mons "$MONS" --argjson ws "$WS" ' +
      '\'{ win: (if $addr != "" then (first($clients[] | select((.address // "" | ascii_downcase) == ($addr | ascii_downcase))) // null) else (if ($active.address // "") != "" then $active else null end) end), monitors: [$mons[] | (.scale // 1) as $s | (if $s > 0 then $s else 1 end) as $sc | {id: .id, name: .name, x: (.x // 0), y: (.y // 0), w: ((.width / $sc) | floor), h: ((.height / $sc) | floor), reserved: (.reserved // [0,0,0,0]), focused: (.focused // false)}], workspaces: [$ws[].id | select(. >= 1)], cursor: $cur }\'',
      "_", requestedAddress
    ]
    stateProc.running = true
  }

  function handleStateLoaded(rawJson) {
    var data = null
    try {
      data = JSON.parse(rawJson || "{}")
    } catch (e) {
      data = null
    }
    if (!data || !data.win || !data.win.address) {
      close()
      return
    }

    var w = data.win
    var addr = normalizeAddr(w.address)
    if (!/^0x[0-9a-f]+$/.test(addr)) {
      close()
      return
    }

    var mons = Array.isArray(data.monitors) ? data.monitors : []
    var mon = null
    for (var i = 0; i < mons.length; i++) {
      if (mons[i].id === w.monitor) { mon = mons[i]; break }
    }
    if (!mon && mons.length > 0) mon = mons[0]

    var ws = w.workspace || {}
    var wsName = String(ws.name || "")

    targetWindow = {
      address: addr,
      title: String(w.title || ""),
      floating: !!w.floating,
      pinned: !!w.pinned,
      fullscreen: typeof w.fullscreen === "number" ? w.fullscreen : 0,
      minimized: wsName === "special:minimized",
      workspaceId: typeof ws.id === "number" ? ws.id : -1,
      monitorId: typeof w.monitor === "number" ? w.monitor : -1,
      at: Array.isArray(w.at) ? w.at : [0, 0],
      size: Array.isArray(w.size) ? w.size : [400, 300]
    }
    monitors = mons
    workspaces = Array.isArray(data.workspaces) ? data.workspaces : []
    activeScreen = screenForMonitor(mon ? mon.name : "")

    var monX = mon ? mon.x : 0
    var monY = mon ? mon.y : 0
    var monW = mon ? mon.w : (activeScreen ? activeScreen.width : 1920)
    var monH = mon ? mon.h : (activeScreen ? activeScreen.height : 1080)
    var res = mon && Array.isArray(mon.reserved) ? mon.reserved : [0, 26, 0, 43]
    var gap = Style.spacing.xs

    var lx = targetWindow.at[0] - monX + Style.space(6)
    var ly = targetWindow.at[1] - monY + Style.space(2)
    if (anchorRight) {
      lx = targetWindow.at[0] + targetWindow.size[0] - monX - Style.space(230)
    }

    var estimatedW = Style.space(230)
    var estimatedH = mainItems.length * Style.spacing.popupRowHeight + Style.spacing.sm * 2
    anchorX = Math.max(res[0] + gap, Math.min(monW - res[2] - estimatedW - gap, lx))
    anchorY = Math.max(res[1] + gap, Math.min(monH - res[3] - estimatedH - gap, ly))

    openSubmenu = ""
    selectedIndex = 0
    submenuIndex = 0
    opened = true

    Qt.callLater(function() {
      keyCatcher.forceActiveFocus()
    })
  }

  function close() {
    opened = false
    openSubmenu = ""
  }

  function triggerMain(item) {
    if (!item || item.separator || !root.targetWindow) return
    if (item.submenu) {
      root.openSubmenu = item.id
      root.submenuIndex = 0
      return
    }
    var addr = root.targetWindow.address
    var target = "window = \"address:" + addr + "\""
    var id = item.id

    if (id === "keepAbove") {
      var pinCmd = 'if [ -x "$HOME/.local/bin/kde-pin" ]; then "$HOME/.local/bin/kde-pin" "$1"; else hyprctl dispatch "hl.dsp.window.float({ action = \\"on\\", window = \\"address:$1\\" })" >/dev/null; hyprctl dispatch "hl.dsp.window.pin({ window = \\"address:$1\\" })" >/dev/null; fi'
      Util.execDetached("sh -c " + Util.shellQuote(pinCmd) + " _ " + Util.shellQuote(addr))
    } else if (id === "maximize") {
      var maxCmd = 'if [ -x "$HOME/.local/bin/kde-maximize" ]; then "$HOME/.local/bin/kde-maximize" "$1"; else hyprctl dispatch "hl.dsp.window.fullscreen({ mode = \\"maximized\\", action = \\"toggle\\", window = \\"address:$1\\" })"; fi'
      Util.execDetached("sh -c " + Util.shellQuote(maxCmd) + " _ " + Util.shellQuote(addr))
    } else if (id === "fullscreen") {
      Hyprland.dispatch("hl.dsp.window.fullscreen({ mode = \"fullscreen\", action = \"toggle\", " + target + " })")
    } else if (id === "minimize") {
      Util.execDetached("omarchy-hyprland-window-minimize " + Util.shellQuote(addr))
    } else if (id === "floating") {
      if (root.targetWindow.pinned) Hyprland.dispatch("hl.dsp.window.pin({ " + target + " })")
      Hyprland.dispatch("hl.dsp.window.float({ action = \"toggle\", " + target + " })")
    } else if (id === "center") {
      if (!root.targetWindow.floating) Hyprland.dispatch("hl.dsp.window.float({ action = \"on\", " + target + " })")
      Hyprland.dispatch("hl.dsp.window.center({ " + target + " })")
    } else if (id === "close") {
      Hyprland.dispatch("hl.dsp.window.close({ " + target + " })")
    }
    Hyprland.refreshToplevels()
    root.close()
  }

  function triggerSub(entry) {
    if (!entry || !root.targetWindow) return
    var addr = root.targetWindow.address
    var target = "window = \"address:" + addr + "\""
    var kind = root.openSubmenu

    if (kind === "quickTile") {
      var action = String(entry.action || "")
      var tileCmd = 'if [ -x "$HOME/.local/bin/kde-quicktile" ]; then "$HOME/.local/bin/kde-quicktile" "$1" "$2"; fi'
      Util.execDetached("sh -c " + Util.shellQuote(tileCmd) + " _ " + Util.shellQuote(action) + " " + Util.shellQuote(addr))
    } else if (kind === "opacity") {
      var val = Number(entry.action)
      if (isFinite(val)) {
        if (val >= 1) {
          Hyprland.dispatch("hl.dsp.window.set_prop({ prop = \"opacity\", value = \"1\", " + target + " })")
          Hyprland.dispatch("hl.dsp.window.set_prop({ prop = \"opacity_inactive\", value = \"1\", " + target + " })")
        } else {
          var inactive = Math.max(0.5, Number((val - 0.05).toFixed(2)))
          Hyprland.dispatch("hl.dsp.window.set_prop({ prop = \"opaque\", value = \"false\", " + target + " })")
          Hyprland.dispatch("hl.dsp.window.set_prop({ prop = \"opacity\", value = \"" + val + "\", " + target + " })")
          Hyprland.dispatch("hl.dsp.window.set_prop({ prop = \"opacity_inactive\", value = \"" + inactive + "\", " + target + " })")
        }
      }
    } else if (kind === "workspace") {
      var wsId = Number(entry.action)
      if (isFinite(wsId) && Math.floor(wsId) === wsId && wsId >= 1) {
        if (root.targetWindow.pinned) Hyprland.dispatch("hl.dsp.window.pin({ " + target + " })")
        Hyprland.dispatch("hl.dsp.window.move({ workspace = \"" + wsId + "\", follow = false, " + target + " })")
      }
    } else if (kind === "monitor") {
      var name = String(entry.action || "").trim()
      if (/^[A-Za-z0-9._-]+$/.test(name)) {
        if (root.targetWindow.pinned) Hyprland.dispatch("hl.dsp.window.pin({ " + target + " })")
        Hyprland.dispatch("hl.dsp.window.move({ monitor = \"" + name + "\", " + target + " })")
      }
    }
    Hyprland.refreshToplevels()
    root.close()
  }

  function stepMain(delta) {
    var list = root.mainItems
    if (!list.length) return
    var idx = root.selectedIndex
    for (var i = 0; i < list.length; i++) {
      idx = (idx + delta + list.length) % list.length
      if (!list[idx].separator) {
        root.selectedIndex = idx
        return
      }
    }
  }

  Process {
    id: stateProc
    property string buf: ""
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) { stateProc.buf += chunk }
    }
    onExited: function(code) {
      var out = stateProc.buf
      stateProc.buf = ""
      root.handleStateLoaded(code === 0 ? out : "{}")
    }
  }

  ShellIpc {
    target: "mateus.windowmenu"

    function toggle(): void {
      if (root.opened) root.close()
      else root.loadAndOpen("", false)
    }
    function openFor(address: string): void {
      root.loadAndOpen(address, true)
    }
    function close(): void {
      root.close()
    }
  }

  PanelWindow {
    id: overlay
    visible: root.opened
    screen: root.activeScreen
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "mateus-windowmenu"

    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
      onClicked: root.close()
    }

    Item {
      id: keyCatcher
      anchors.fill: parent
      focus: root.opened

      Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape) {
          event.accepted = true
          if (root.openSubmenu) root.openSubmenu = ""
          else root.close()
        } else if (root.openSubmenu) {
          var subs = root.submenuItems
          if (event.key === Qt.Key_Left) {
            event.accepted = true
            root.openSubmenu = ""
          } else if (event.key === Qt.Key_Down && subs.length > 0) {
            event.accepted = true
            root.submenuIndex = (root.submenuIndex + 1) % subs.length
          } else if (event.key === Qt.Key_Up && subs.length > 0) {
            event.accepted = true
            root.submenuIndex = (root.submenuIndex - 1 + subs.length) % subs.length
          } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && subs.length > 0) {
            event.accepted = true
            root.triggerSub(subs[root.submenuIndex])
          }
        } else {
          if (event.key === Qt.Key_Down) {
            event.accepted = true
            root.stepMain(1)
          } else if (event.key === Qt.Key_Up) {
            event.accepted = true
            root.stepMain(-1)
          } else if (event.key === Qt.Key_Right) {
            var cur = root.mainItems[root.selectedIndex]
            if (cur && cur.submenu) {
              event.accepted = true
              root.openSubmenu = cur.id
              root.submenuIndex = 0
            }
          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            event.accepted = true
            root.triggerMain(root.mainItems[root.selectedIndex])
          }
        }
      }

      BorderSurface {
        id: menu

        function widestRow() {
          var w = 0
          for (var i = 0; i < menuCol.children.length; i++) {
            var child = menuCol.children[i]
            if (child.visible && typeof child.contentWidth === "number" && child.contentWidth > w) {
              w = child.contentWidth
            }
          }
          return w
        }

        width: Math.max(Style.space(180), Math.ceil(widestRow())) + padding * 2
        height: menuCol.implicitHeight + padding * 2
        x: Math.max(Style.spacing.xs, Math.min(overlay.width - width - Style.spacing.xs, root.anchorX))
        y: Math.max(Style.spacing.xs, Math.min(overlay.height - height - Style.spacing.xs, root.anchorY))
        radius: Style.cornerRadius
        color: Commons.Color.popups.background
        borderSpec: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, Style.normalBorderWidth)
        padding: Style.spacing.sm
        opacity: root.opened ? 1 : 0
        scale: root.opened ? 1 : 0.97

        Behavior on opacity { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }

        MouseArea {
          anchors.fill: parent
          acceptedButtons: Qt.LeftButton | Qt.RightButton
          onClicked: function(event) { event.accepted = true }
        }

        Column {
          id: menuCol
          x: menu.contentLeftInset
          y: menu.contentTopInset
          width: menu.width - menu.contentLeftInset - menu.contentRightInset

          Repeater {
            model: root.mainItems

            delegate: Item {
              id: rowWrap
              required property var modelData
              required property int index

              readonly property real contentWidth: modelData.separator ? 0 : menuRow.contentWidth
              width: parent.width
              height: modelData.separator ? Style.spacing.xs + 1 : Style.spacing.popupRowHeight

              Rectangle {
                visible: !!rowWrap.modelData.separator
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 1
                color: Util.alpha(Commons.Color.popups.text, 0.14)
              }

              PopupMenuRow {
                id: menuRow
                visible: !rowWrap.modelData.separator
                width: parent.width
                text: String(rowWrap.modelData.text || "")
                checked: !!rowWrap.modelData.checked
                submenu: !!rowWrap.modelData.submenu
                submenuBefore: submenu.x < menu.x
                highlighted: (root.selectedIndex === rowWrap.index) || (!!rowWrap.modelData.submenu && root.openSubmenu === rowWrap.modelData.id)
                onHoveredChanged: {
                  if (hovered) {
                    root.selectedIndex = rowWrap.index
                    root.openSubmenu = rowWrap.modelData.submenu ? rowWrap.modelData.id : ""
                    root.submenuIndex = 0
                  }
                }
                onTriggered: root.triggerMain(rowWrap.modelData)
              }
            }
          }
        }
      }

      BorderSurface {
        id: submenu

        function widestRow() {
          var w = 0
          for (var i = 0; i < subCol.children.length; i++) {
            var child = subCol.children[i]
            if (child.visible && typeof child.contentWidth === "number" && child.contentWidth > w) {
              w = child.contentWidth
            }
          }
          return w
        }

        visible: root.opened && root.openSubmenu !== "" && root.submenuItems.length > 0
        width: Math.max(Style.space(150), Math.ceil(widestRow())) + padding * 2
        height: subCol.implicitHeight + padding * 2
        x: {
          var after = menu.x + menu.width - Style.normalBorderWidth
          var before = menu.x - width + Style.normalBorderWidth
          return (after + width <= overlay.width - Style.spacing.xs) ? after : Math.max(Style.spacing.xs, before)
        }
        y: {
          var rowIdx = 0
          for (var i = 0; i < root.mainItems.length; i++) {
            if (root.mainItems[i].id === root.openSubmenu) { rowIdx = i; break }
          }
          var targetY = menu.y + menuCol.y + rowIdx * Style.spacing.popupRowHeight - contentTopInset
          return Math.max(Style.spacing.xs, Math.min(overlay.height - height - Style.spacing.xs, targetY))
        }
        radius: Style.cornerRadius
        color: Commons.Color.popups.background
        borderSpec: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, Style.normalBorderWidth)
        padding: Style.spacing.sm

        Column {
          id: subCol
          x: submenu.contentLeftInset
          y: submenu.contentTopInset
          width: submenu.width - submenu.contentLeftInset - submenu.contentRightInset

          Repeater {
            model: root.submenuItems

            delegate: PopupMenuRow {
              required property var modelData
              required property int index

              text: String(modelData.text || "")
              checked: !!modelData.checked
              highlighted: root.submenuIndex === index
              onHoveredChanged: if (hovered) root.submenuIndex = index
              onTriggered: root.triggerSub(modelData)
            }
          }
        }
      }
    }
  }
}
