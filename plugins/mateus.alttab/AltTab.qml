import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// KDE-style visual MRU Alt+Tab task switcher with live ScreencopyView thumbnails,
// app icons, workspace badges, and special:minimized restore support.
Item {
  id: root

  property var shell: null
  property var manifest: null

  property bool opened: false
  property bool loading: false
  property int pendingDelta: 0
  property int selectedIndex: 0
  property var windows: []
  property var activeScreen: null

  readonly property int thumbWidth: Style.space(220)
  readonly property int thumbHeight: Style.space(132)
  readonly property int cardPadding: Style.space(10)
  readonly property int cardWidth: thumbWidth + cardPadding * 2
  readonly property int cardSpacing: Style.space(12)
  readonly property int panelPadding: Style.space(18)

  readonly property int maxColumns: {
    var sw = activeScreen ? activeScreen.width : 1920
    var usable = Math.max(cardWidth, sw - Style.space(120))
    var fit = Math.floor((usable + cardSpacing) / (cardWidth + cardSpacing))
    return Math.max(1, Math.min(5, fit))
  }
  readonly property int columns: Math.max(1, Math.min(maxColumns, windows.length))
  readonly property int gridWidth: columns * cardWidth + (columns - 1) * cardSpacing

  Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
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

  function stepSelection(delta) {
    if (!windows || windows.length === 0) {
      selectedIndex = 0
      return
    }
    var n = windows.length
    selectedIndex = ((selectedIndex + delta) % n + n) % n
  }

  function stepGrid(dx, dy) {
    if (!windows || windows.length === 0) return
    var n = windows.length
    var cols = Math.max(1, columns)
    var next = selectedIndex + dx + dy * cols
    if (next >= 0 && next < n) {
      selectedIndex = next
    } else if (dx !== 0) {
      selectedIndex = ((selectedIndex + dx) % n + n) % n
    }
  }

  function startOrStep(delta) {
    if (opened && !loading) {
      stepSelection(delta)
      return
    }
    pendingDelta += delta
    if (!loading) {
      activeScreen = focusedScreenObject()
      loading = true
      clientsProc.running = false
      clientsProc.buf = ""
      clientsProc.running = true
    }
  }

  function handleClientsLoaded(rawJson) {
    loading = false
    var delta = pendingDelta
    pendingDelta = 0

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
      // Include normal workspaces, minimized windows, and special dropdowns (ciel, qconsole, terminal, etc.).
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
        focusHistoryID: typeof c.focusHistoryID === "number" ? c.focusHistoryID : 999999,
        tags: Array.isArray(c.tags) ? c.tags : [],
        toplevel: tl ? tl.wayland : null,
        iconSource: iconForClass(cls)
      })
    }

    list.sort(function(a, b) {
      return a.focusHistoryID - b.focusHistoryID
    })

    if (list.length === 0) {
      opened = false
      windows = []
      return
    }

    windows = list
    if (list.length === 1) {
      selectedIndex = 0
    } else {
      selectedIndex = ((delta) % list.length + list.length) % list.length
    }

    opened = true
    Qt.callLater(function() {
      keyCatcher.forceActiveFocus()
    })
  }

  function activateEntry(entry) {
    if (!entry || !entry.address) {
      cancel()
      return
    }
    var addr = entry.address
    var target = "window = \"address:" + addr + "\""

    opened = false
    pendingDelta = 0
    loading = false

    if (entry.minimized) {
      var mon = Hyprland.focusedMonitor
      var wsId = mon && mon.activeWorkspace ? mon.activeWorkspace.id : -1
      if (wsId >= 1) {
        var tags = entry.tags || []
        for (var i = 0; i < tags.length; i++) {
          var t = String(tags[i] || "").replace(/\*$/, "")
          if (/^omarchy-minimized-from-[0-9]+$/.test(t)) {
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

  function confirm() {
    if (!opened) {
      // Handle ultra-fast Alt tap released before hyprctl clients -j returned.
      if (loading) {
        pendingConfirm = true
      }
      return
    }
    var entry = (selectedIndex >= 0 && selectedIndex < windows.length) ? windows[selectedIndex] : null
    activateEntry(entry)
  }

  property bool pendingConfirm: false

  function cancel() {
    opened = false
    loading = false
    pendingDelta = 0
    pendingConfirm = false
  }

  Process {
    id: clientsProc
    property string buf: ""
    command: ["hyprctl", "clients", "-j"]
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) {
        clientsProc.buf += chunk
      }
    }
    onExited: function(exitCode) {
      var out = clientsProc.buf
      clientsProc.buf = ""
      root.handleClientsLoaded(exitCode === 0 ? out : "[]")
      if (root.pendingConfirm) {
        root.pendingConfirm = false
        root.confirm()
      }
    }
  }

  ShellIpc {
    target: "mateus.alttab"

    function next(): void { root.startOrStep(1) }
    function prev(): void { root.startOrStep(-1) }
    function confirm(): void { root.confirm() }
    function cancel(): void { root.cancel() }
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
    WlrLayershell.namespace: "mateus-alttab"

    // Scrim backdrop; clicking outside cancels.
    Rectangle {
      anchors.fill: parent
      color: Commons.Color.menu.scrim
      opacity: root.opened ? 1 : 0
      Behavior on opacity {
        NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic }
      }

      MouseArea {
        anchors.fill: parent
        onClicked: root.cancel()
      }
    }

    Item {
      id: keyCatcher
      anchors.fill: parent
      focus: root.opened

      Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape) {
          event.accepted = true
          root.cancel()
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
          event.accepted = true
          root.confirm()
        } else if (event.key === Qt.Key_Backtab || (event.key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier))) {
          event.accepted = true
          root.stepSelection(-1)
        } else if (event.key === Qt.Key_Tab) {
          event.accepted = true
          root.stepSelection(1)
        } else if (event.key === Qt.Key_Right) {
          event.accepted = true
          root.stepGrid(1, 0)
        } else if (event.key === Qt.Key_Left) {
          event.accepted = true
          root.stepGrid(-1, 0)
        } else if (event.key === Qt.Key_Down) {
          event.accepted = true
          root.stepGrid(0, 1)
        } else if (event.key === Qt.Key_Up) {
          event.accepted = true
          root.stepGrid(0, -1)
        }
      }

      Keys.onReleased: function(event) {
        if (event.key === Qt.Key_Alt || event.key === Qt.Key_Meta) {
          event.accepted = true
          root.confirm()
        }
      }

      BorderSurface {
        id: panelCard
        anchors.centerIn: parent
        width: root.gridWidth + root.panelPadding * 2
        height: contentCol.implicitHeight + root.panelPadding * 2
        color: Commons.Color.menu.background
        borderSpec: Border.surfaceSpec("menu", "border", Commons.Color.menu.border, Math.max(1, Style.space(2)))
        radius: Style.cornerRadius
        opacity: root.opened ? 1 : 0
        scale: root.opened ? 1 : 0.97

        Behavior on opacity {
          NumberAnimation { duration: Style.duration(150); easing.type: Easing.OutCubic }
        }
        Behavior on scale {
          NumberAnimation { duration: Style.duration(150); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
        }

        // Prevent clicks inside the panel from falling through to the scrim.
        MouseArea {
          anchors.fill: parent
        }

        Column {
          id: contentCol
          anchors {
            fill: parent
            margins: root.panelPadding
          }
          spacing: Style.space(12)

          Grid {
            id: grid
            columns: root.columns
            spacing: root.cardSpacing

            Repeater {
              model: root.windows

              delegate: Rectangle {
                id: card
                required property var modelData
                required property int index

                readonly property bool selected: index === root.selectedIndex

                width: root.cardWidth
                height: cardCol.implicitHeight + root.cardPadding * 2
                radius: Math.max(4, Style.cornerRadius - 2)
                color: selected
                  ? Commons.Color.menu.selectedBackground
                  : (cardMouse.containsMouse ? Util.alpha(Commons.Color.menu.selectedBackground, 0.35) : Util.alpha(Commons.Color.background, 0.35))
                border.width: selected ? 2 : 1
                border.color: selected
                  ? Commons.Color.accent
                  : Util.alpha(Commons.Color.menu.border, 0.4)

                Column {
                  id: cardCol
                  anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: root.cardPadding
                  }
                  spacing: Style.space(8)

                  // Thumbnail area
                  Rectangle {
                    id: thumbBox
                    width: root.thumbWidth
                    height: root.thumbHeight
                    radius: Math.max(2, Style.cornerRadius - 4)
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

                    // Fallback icon for minimized / uncapturable windows
                    Column {
                      anchors.centerIn: parent
                      spacing: Style.space(6)
                      visible: !capture.hasContent

                      Image {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Style.space(40)
                        height: Style.space(40)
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
                        color: Util.alpha(Commons.Color.menu.text, 0.75)
                        font.family: Style.font.family
                        font.pixelSize: Math.max(10, Style.font.caption)
                      }
                    }

                    // Workspace / minimized / dropdown badge
                    Rectangle {
                      anchors.top: parent.top
                      anchors.right: parent.right
                      anchors.margins: Style.space(6)
                      radius: Math.max(2, Style.cornerRadius - 6)
                      color: Util.alpha(Commons.Color.background, 0.85)
                      border.width: 1
                      border.color: Util.alpha((card.modelData.minimized || card.modelData.special) ? Commons.Color.accent : Commons.Color.menu.border, 0.55)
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
                  }

                  // Icon + title footer
                  Row {
                    width: parent.width
                    spacing: Style.space(8)

                    Image {
                      width: Style.space(20)
                      height: Style.space(20)
                      anchors.verticalCenter: parent.verticalCenter
                      source: card.modelData.iconSource || ""
                      fillMode: Image.PreserveAspectFit
                      asynchronous: true
                      smooth: true
                      mipmap: true
                    }

                    Text {
                      width: parent.width - Style.space(28)
                      anchors.verticalCenter: parent.verticalCenter
                      textFormat: Text.PlainText
                      text: root.displayNameFor(card.modelData)
                      elide: Text.ElideRight
                      color: card.selected ? Commons.Color.menu.selectedText : Commons.Color.menu.text
                      font.family: Style.font.family
                      font.pixelSize: Style.font.body
                      font.bold: card.selected
                    }
                  }
                }

                MouseArea {
                  id: cardMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onEntered: root.selectedIndex = card.index
                  onClicked: root.activateEntry(card.modelData)
                }
              }
            }
          }

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            textFormat: Text.PlainText
            text: strings.t("hint")
            color: Util.alpha(Commons.Color.menu.text, 0.55)
            font.family: Style.font.family
            font.pixelSize: Math.max(10, Style.font.caption)
          }
        }
      }
    }
  }
}
