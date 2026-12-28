import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// KDE-style desktop right-click context menu.
// Captures empty-wallpaper clicks on WlrLayer.Bottom (above omarchy-background,
// below every window, bar, and dock) and opens its popup menu on WlrLayer.Overlay.
Item {
  id: root

  property var shell: null
  property var manifest: null

  property bool menuOpen: false
  property bool catcherReady: false
  property var menuScreen: null
  property real clickX: 0
  property real clickY: 0
  property int targetWorkspaceId: -1
  property string targetMonitorName: ""
  property string currentLayout: "dwindle"
  property string openSubmenu: ""
  property int selectedIndex: 0
  property int submenuIndex: 0

  Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  readonly property var menuItems: [
    { id: "terminal", text: strings.t("openTerminal") },
    { id: "files", text: strings.t("openFiles") },
    { id: "sep1", separator: true },
    { id: "overview", text: strings.t("windowOverview") },
    { id: "showDesktop", text: strings.t("showDesktop") },
    { id: "sep2", separator: true },
    { id: "wallpaper", text: strings.t("changeWallpaper") },
    { id: "themes", text: strings.t("themesAppearance") },
    { id: "display", text: strings.t("displaySettings") },
    { id: "layout", text: strings.t("workspaceLayout"), submenu: true },
    { id: "sep3", separator: true },
    { id: "omarchyMenu", text: strings.t("omarchyMenu") },
    { id: "lock", text: strings.t("lockScreen") }
  ]

  readonly property var layoutItems: [
    { mode: "dwindle", text: strings.t("layoutTiling") },
    { mode: "floating", text: strings.t("layoutFloating") },
    { mode: "scrolling", text: strings.t("layoutScrolling") }
  ]

  function openMenu(screenObj, x, y) {
    menuScreen = screenObj || (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null)
    clickX = x
    clickY = y
    openSubmenu = ""
    selectedIndex = 0
    submenuIndex = 0

    var mon = menuScreen ? Hyprland.monitorFor(menuScreen) : Hyprland.focusedMonitor
    targetMonitorName = mon && mon.name ? String(mon.name) : ""
    targetWorkspaceId = mon && mon.activeWorkspace ? mon.activeWorkspace.id : -1

    menuOpen = true
    if (targetWorkspaceId >= 1) {
      layoutProc.buf = ""
      layoutProc.running = false
      layoutProc.command = ["omarchy-hyprland-workspace-layout-current", String(targetWorkspaceId)]
      layoutProc.running = true
    }

    Qt.callLater(function() {
      keyCatcher.forceActiveFocus()
    })
  }

  function closeMenu() {
    menuOpen = false
    openSubmenu = ""
  }

  function triggerItem(item) {
    if (!item || item.separator) return
    if (item.submenu) {
      openSubmenu = item.id
      submenuIndex = 0
      return
    }
    var id = item.id
    closeMenu()

    if (id === "terminal") {
      Util.execDetached("omarchy-launch-terminal")
    } else if (id === "files") {
      Util.execDetached("omarchy-launch-files")
    } else if (id === "overview") {
      Util.execDetached("omarchy-shell -q mateus.overview toggle")
    } else if (id === "showDesktop") {
      Util.execDetached('sh -c ' + Util.shellQuote('if [ -x "$HOME/.local/bin/kde-show-desktop" ]; then "$HOME/.local/bin/kde-show-desktop"; fi'))
    } else if (id === "wallpaper") {
      Util.execDetached('sh -c ' + Util.shellQuote('if command -v aether >/dev/null 2>&1; then aether; else omarchy-menu toggle background; fi'))
    } else if (id === "themes") {
      Util.execDetached("omarchy-menu toggle theme")
    } else if (id === "display") {
      Util.execDetached("omarchy-shell shell toggle omarchy.monitor")
    } else if (id === "omarchyMenu") {
      Util.execDetached("omarchy-menu toggle root")
    } else if (id === "lock") {
      Util.execDetached("omarchy-system-lock")
    }
  }

  function setLayout(mode) {
    if (mode !== "dwindle" && mode !== "floating" && mode !== "scrolling") return
    var monName = root.targetMonitorName
    closeMenu()
    var cmd = "omarchy-hyprland-workspace-layout-toggle " + mode
      + ' && if [[ $(omarchy-hyprland-workspace-layout-default) != "' + mode + '" ]]; then omarchy-hyprland-workspace-layout-default ' + mode + "; fi"
    if (monName && /^[A-Za-z0-9._-]+$/.test(monName)) {
      cmd = "hyprctl dispatch " + Util.shellQuote('hl.dsp.focus({ monitor = "' + monName + '" })') + " >/dev/null && { " + cmd + "; }"
    }
    Util.execDetached(cmd)
  }

  function stepMain(delta) {
    var list = root.menuItems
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
    id: layoutProc
    property string buf: ""
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) { layoutProc.buf += chunk }
    }
    onExited: function(code) {
      var mode = layoutProc.buf.trim()
      layoutProc.buf = ""
      if (code === 0 && mode) root.currentLayout = mode
    }
  }

  // Keep mateus-desktopmenu mapped above omarchy-background's WlrLayer.Bottom
  // video click-catcher, which can map after this plugin on startup or when
  // switching to a video wallpaper.
  function reassertCatcher() {
    if (root.catcherReady) {
      root.catcherReady = false
      remapTimer.restart()
    } else {
      root.catcherReady = true
    }
  }

  Timer {
    id: reassertTimer
    interval: 200
    repeat: false
    onTriggered: root.reassertCatcher()
  }

  Timer {
    id: remapTimer
    interval: 40
    repeat: false
    onTriggered: root.catcherReady = true
  }

  Component.onCompleted: reassertTimer.start()

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (!event || String(event.name) !== "openlayer") return
      var ns = String(event.data || "")
      if (ns.indexOf("omarchy-background") >= 0 || ns.indexOf("owe-background") >= 0) {
        reassertTimer.restart()
      }
    }
  }

  ShellIpc {
    target: "mateus.desktopmenu"

    function openAt(x: int, y: int): void {
      var mon = Hyprland.focusedMonitor
      var screenObj = null
      var screens = Quickshell.screens
      if (mon && mon.name) {
        for (var i = 0; i < screens.length; i++) {
          if (String(screens[i].name) === String(mon.name)) { screenObj = screens[i]; break }
        }
      }
      root.openMenu(screenObj, x, y)
    }
    function close(): void { root.closeMenu() }
  }

  // Click-catcher layer on each screen: above wallpaper, below all windows/bar/dock.
  Variants {
    model: Quickshell.screens

    delegate: Component {
      PanelWindow {
        id: catcher
        required property var modelData

        screen: modelData
        visible: root.catcherReady
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "mateus-desktopmenu"
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        MouseArea {
          anchors.fill: parent
          acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
          onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton) {
              root.openMenu(catcher.modelData, mouse.x, mouse.y)
            } else if (mouse.button === Qt.MiddleButton) {
              Util.execDetached("omarchy-shell -q mateus.overview toggle")
            } else if (root.menuOpen) {
              root.closeMenu()
            }
          }
          onDoubleClicked: function(mouse) {
            if (mouse.button === Qt.LeftButton) {
              Util.execDetached("omarchy-menu toggle background")
              mouse.accepted = true
            }
          }
        }
      }
    }
  }

  // Popup overlay window: always rendered cleanly above windows, bar, and dock.
  PanelWindow {
    id: overlay
    visible: root.menuOpen
    screen: root.menuScreen
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "mateus-desktopmenu-popup"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.menuOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
      onClicked: root.closeMenu()
    }

    Item {
      id: keyCatcher
      anchors.fill: parent
      focus: root.menuOpen

      Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape) {
          event.accepted = true
          if (root.openSubmenu) root.openSubmenu = ""
          else root.closeMenu()
        } else if (root.openSubmenu === "layout") {
          var subs = root.layoutItems
          if (event.key === Qt.Key_Left) {
            event.accepted = true
            root.openSubmenu = ""
          } else if (event.key === Qt.Key_Down) {
            event.accepted = true
            root.submenuIndex = (root.submenuIndex + 1) % subs.length
          } else if (event.key === Qt.Key_Up) {
            event.accepted = true
            root.submenuIndex = (root.submenuIndex - 1 + subs.length) % subs.length
          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            event.accepted = true
            root.setLayout(subs[root.submenuIndex].mode)
          }
        } else {
          if (event.key === Qt.Key_Down) {
            event.accepted = true
            root.stepMain(1)
          } else if (event.key === Qt.Key_Up) {
            event.accepted = true
            root.stepMain(-1)
          } else if (event.key === Qt.Key_Right) {
            var cur = root.menuItems[root.selectedIndex]
            if (cur && cur.submenu) {
              event.accepted = true
              root.openSubmenu = cur.id
              root.submenuIndex = 0
            }
          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            event.accepted = true
            root.triggerItem(root.menuItems[root.selectedIndex])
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

        readonly property int marginTop: Style.space(32)
        readonly property int marginBottom: Style.space(52)

        width: Math.max(Style.space(200), Math.ceil(widestRow())) + padding * 2
        height: menuCol.implicitHeight + padding * 2
        x: Math.max(Style.spacing.sm, Math.min(overlay.width - width - Style.spacing.sm, root.clickX))
        y: Math.max(marginTop, Math.min(overlay.height - height - marginBottom, root.clickY))
        radius: Style.cornerRadius
        color: Commons.Color.popups.background
        borderSpec: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, Style.normalBorderWidth)
        padding: Style.spacing.sm
        opacity: root.menuOpen ? 1 : 0
        scale: root.menuOpen ? 1 : 0.97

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
            model: root.menuItems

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
                onTriggered: root.triggerItem(rowWrap.modelData)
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

        visible: root.menuOpen && root.openSubmenu === "layout"
        width: Math.max(Style.space(140), Math.ceil(widestRow())) + padding * 2
        height: subCol.implicitHeight + padding * 2
        x: {
          var after = menu.x + menu.width - Style.normalBorderWidth
          var before = menu.x - width + Style.normalBorderWidth
          return (after + width <= overlay.width - Style.spacing.sm) ? after : Math.max(Style.spacing.sm, before)
        }
        y: {
          var offsetY = 0
          for (var i = 0; i < root.menuItems.length; i++) {
            var item = root.menuItems[i]
            if (item.id === "layout") break
            offsetY += item.separator ? (Style.spacing.xs + 1) : Style.spacing.popupRowHeight
          }
          var targetY = menu.y + menuCol.y + offsetY - contentTopInset
          return Math.max(Style.spacing.sm, Math.min(overlay.height - height - Style.spacing.sm, targetY))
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
            model: root.layoutItems

            delegate: PopupMenuRow {
              required property var modelData
              required property int index

              text: String(modelData.text || "")
              checked: root.currentLayout === modelData.mode
              highlighted: root.submenuIndex === index
              onHoveredChanged: if (hovered) root.submenuIndex = index
              onTriggered: root.setLayout(modelData.mode)
            }
          }
        }
      }
    }
  }
}
