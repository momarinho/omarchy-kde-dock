import QtQuick
import Quickshell.Hyprland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "DockModel.js" as DockModel

BorderSurface {
  id: menu

  property var dockWindow: null
  readonly property alias menuColumn: menuColumn

  function rowForSubmenu(name) {
    return name === "position" ? positionRow
      : name === "layout" ? layoutRow
      : name === "visibility" ? visibilityRow
      : name === "background" ? backgroundRow
      : name === "align" ? alignRow
      : name === "iconSize" ? iconSizeRow
      : name === "quickTile" ? quickTileRow
      : name === "opacity" ? opacityRow
      : name === "workspace" ? moveWorkspaceRow
      : name === "monitor" ? moveMonitorRow
      : null
  }

  readonly property var item: dockWindow.menuItem
  readonly property var targetWindow: dockWindow.menuWindow || (item && dockWindow.dock ? dockWindow.dock.primaryWindow(item) : null)
  readonly property bool hasEntry: !!item && !!dockWindow.dock && !!dockWindow.dock.entryFor(item)
  readonly property bool running: !!item && item.windows.length > 0

  function widestRow() {
    var width = 0
    for (var i = 0; i < menuColumn.children.length; i++) {
      var row = menuColumn.children[i]
      if (row.visible && typeof row.contentWidth === "number" && row.contentWidth > width) {
        width = row.contentWidth
      }
    }
    return width
  }

  visible: dockWindow.contentShown && (!!item || dockWindow.settingsMenu)
  width: Math.max(Style.space(140), Math.ceil(widestRow())) + padding * 2
  height: menuColumn.implicitHeight + padding * 2
  x: dockWindow.popupX(dockWindow.menuSlot, menu)
  y: dockWindow.popupY(dockWindow.menuSlot, menu)
  radius: Style.cornerRadius
  color: Commons.Color.popups.background
  borderSpec: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, Style.normalBorderWidth)
  padding: Style.spacing.sm

  Column {
    id: menuColumn
    x: menu.contentLeftInset
    y: menu.contentTopInset
    width: menu.width - menu.contentLeftInset - menu.contentRightInset

    PopupMenuRow {
      id: positionRow
      visible: dockWindow.settingsMenu
      text: Commons.I18n.t("dock.position")
      submenu: true
      submenuBefore: dockWindow.submenuBefore
      highlighted: dockWindow.openSubmenu === "position"
      onHoveredChanged: if (hovered) dockWindow.openSubmenu = "position"
      onTriggered: dockWindow.openSubmenu = "position"
    }

    PopupMenuRow {
      id: layoutRow
      visible: dockWindow.settingsMenu
      text: Commons.I18n.t("dock.layout")
      submenu: true
      submenuBefore: dockWindow.submenuBefore
      highlighted: dockWindow.openSubmenu === "layout"
      onHoveredChanged: if (hovered) {
        dockWindow.openSubmenu = "layout"
        if (dockWindow.dock) dockWindow.dock.readMode(dockWindow.workspaceId, true)
      }
      onTriggered: {
        dockWindow.openSubmenu = "layout"
        if (dockWindow.dock) dockWindow.dock.readMode(dockWindow.workspaceId, true)
      }
    }

    PopupMenuRow {
      id: visibilityRow
      visible: dockWindow.settingsMenu
      text: Commons.I18n.t("dock.visibility")
      submenu: true
      submenuBefore: dockWindow.submenuBefore
      highlighted: dockWindow.openSubmenu === "visibility"
      onHoveredChanged: if (hovered) dockWindow.openSubmenu = "visibility"
      onTriggered: dockWindow.openSubmenu = "visibility"
    }

    PopupMenuRow {
      id: backgroundRow
      visible: dockWindow.settingsMenu
      text: Commons.I18n.t("dock.background")
      submenu: true
      submenuBefore: dockWindow.submenuBefore
      highlighted: dockWindow.openSubmenu === "background"
      onHoveredChanged: if (hovered) dockWindow.openSubmenu = "background"
      onTriggered: dockWindow.openSubmenu = "background"
    }

    PopupMenuRow {
      id: extendRow
      visible: dockWindow.settingsMenu
      text: dockWindow.tr("extendToEdges")
      checked: dockWindow.extend
      onHoveredChanged: if (hovered) dockWindow.openSubmenu = ""
      onTriggered: {
        if (dockWindow.dock) dockWindow.dock.setDockOption("extend", !dockWindow.extend)
        dockWindow.closeMenu()
      }
    }

    PopupMenuRow {
      id: alignRow
      visible: dockWindow.settingsMenu
      text: dockWindow.tr("alignment")
      submenu: true
      submenuBefore: dockWindow.submenuBefore
      highlighted: dockWindow.openSubmenu === "align"
      onHoveredChanged: if (hovered) dockWindow.openSubmenu = "align"
      onTriggered: dockWindow.openSubmenu = "align"
    }

    PopupMenuRow {
      id: iconSizeRow
      visible: dockWindow.settingsMenu
      text: dockWindow.tr("iconSize")
      submenu: true
      submenuBefore: dockWindow.submenuBefore
      highlighted: dockWindow.openSubmenu === "iconSize"
      onHoveredChanged: if (hovered) dockWindow.openSubmenu = "iconSize"
      onTriggered: dockWindow.openSubmenu = "iconSize"
    }

    PopupMenuRow {
      id: windowPreviewsRow
      visible: dockWindow.settingsMenu
      text: dockWindow.tr("windowPreviews")
      checked: dockWindow.windowPreviews
      onHoveredChanged: if (hovered) dockWindow.openSubmenu = ""
      onTriggered: {
        if (dockWindow.dock) dockWindow.dock.setDockOption("windowPreviews", !dockWindow.windowPreviews)
        dockWindow.closeMenu()
      }
    }

    PopupMenuRow {
      id: showDesktopButtonRow
      visible: dockWindow.settingsMenu
      text: dockWindow.tr("showDesktopButton")
      checked: dockWindow.showDesktopButton
      onHoveredChanged: if (hovered) dockWindow.openSubmenu = ""
      onTriggered: {
        if (dockWindow.dock) dockWindow.dock.setDockOption("showDesktopButton", !dockWindow.showDesktopButton)
        dockWindow.closeMenu()
      }
    }

    Rectangle {
      visible: dockWindow.settingsMenu
      width: parent.width
      height: 1
      color: Util.alpha(Commons.Color.popups.text, 0.14)
    }

    PopupMenuRow {
      id: overviewRow
      visible: dockWindow.settingsMenu
      text: dockWindow.tr("windowOverview")
      onHoveredChanged: if (hovered) dockWindow.openSubmenu = ""
      onTriggered: {
        if (dockWindow.dock) dockWindow.dock.openOverview()
        dockWindow.closeMenu()
      }
    }

    PopupMenuRow {
      id: showDesktopRow
      visible: dockWindow.settingsMenu
      text: dockWindow.tr("showDesktop")
      onHoveredChanged: if (hovered) dockWindow.openSubmenu = ""
      onTriggered: {
        if (dockWindow.dock) dockWindow.dock.showDesktop()
        dockWindow.closeMenu()
      }
    }

    Repeater {
      model: menu.hasEntry && menu.item && menu.item.windows.length > 1 ? menu.item.windows : []

      delegate: PopupMenuRow {
        required property var modelData
        text: DockModel.truncateLabel(
          (modelData.toplevel && modelData.toplevel.title) || dockWindow.tr("untitledWindow"),
          34
        )
        checked: !!(modelData.toplevel && modelData.toplevel.activated)
        onTriggered: {
          if (dockWindow.dock) dockWindow.dock.bringForward(modelData)
          dockWindow.closeMenu()
        }
      }
    }

    Rectangle {
      visible: menu.hasEntry && menu.item && menu.item.windows.length > 1
      width: parent.width
      height: 1
      color: Util.alpha(Commons.Color.popups.text, 0.14)
    }

    PopupMenuRow {
      visible: !dockWindow.settingsMenu && menu.running && !!menu.targetWindow
      text: dockWindow.tr("keepAbove")
      checked: !!(menu.targetWindow && menu.targetWindow.pinned)
      onHoveredChanged: if (hovered) dockWindow.openSubmenu = ""
      onTriggered: {
        if (dockWindow.dock && menu.targetWindow) dockWindow.dock.togglePinWindow(menu.targetWindow)
        dockWindow.closeMenu()
      }
    }

    PopupMenuRow {
      visible: !dockWindow.settingsMenu && menu.running && !!menu.targetWindow
      text: dockWindow.tr("maximize")
      onHoveredChanged: if (hovered) dockWindow.openSubmenu = ""
      onTriggered: {
        if (dockWindow.dock && menu.targetWindow) dockWindow.dock.toggleMaximizeWindow(menu.targetWindow)
        dockWindow.closeMenu()
      }
    }

    PopupMenuRow {
      visible: !dockWindow.settingsMenu && menu.running && !!menu.targetWindow
      text: dockWindow.tr("fullscreen")
      checked: !!(menu.targetWindow && (menu.targetWindow.fullscreen || 0) >= 2)
      onHoveredChanged: if (hovered) dockWindow.openSubmenu = ""
      onTriggered: {
        if (dockWindow.dock && menu.targetWindow) dockWindow.dock.toggleFullscreenWindow(menu.targetWindow)
        dockWindow.closeMenu()
      }
    }

    PopupMenuRow {
      visible: !dockWindow.settingsMenu && menu.running && !!menu.targetWindow && !menu.targetWindow.minimized
      text: dockWindow.tr("minimize")
      onHoveredChanged: if (hovered) dockWindow.openSubmenu = ""
      onTriggered: {
        if (dockWindow.dock && menu.targetWindow) dockWindow.dock.minimizeWindow(menu.targetWindow)
        dockWindow.closeMenu()
      }
    }

    PopupMenuRow {
      visible: !dockWindow.settingsMenu && menu.running && !!menu.targetWindow
      text: dockWindow.tr("floating")
      checked: !!(menu.targetWindow && menu.targetWindow.floating)
      onHoveredChanged: if (hovered) dockWindow.openSubmenu = ""
      onTriggered: {
        if (dockWindow.dock && menu.targetWindow) dockWindow.dock.toggleFloatWindow(menu.targetWindow)
        dockWindow.closeMenu()
      }
    }

    PopupMenuRow {
      visible: !dockWindow.settingsMenu && menu.running && !!menu.targetWindow
      text: dockWindow.tr("centerWindow")
      onHoveredChanged: if (hovered) dockWindow.openSubmenu = ""
      onTriggered: {
        if (dockWindow.dock && menu.targetWindow) dockWindow.dock.centerWindow(menu.targetWindow)
        dockWindow.closeMenu()
      }
    }

    PopupMenuRow {
      id: quickTileRow
      visible: !dockWindow.settingsMenu && menu.running && !!menu.targetWindow
      text: dockWindow.tr("quickTile")
      submenu: true
      submenuBefore: dockWindow.submenuBefore
      highlighted: dockWindow.openSubmenu === "quickTile"
      onHoveredChanged: if (hovered) dockWindow.openSubmenu = "quickTile"
      onTriggered: dockWindow.openSubmenu = "quickTile"
    }

    PopupMenuRow {
      id: opacityRow
      visible: !dockWindow.settingsMenu && menu.running && !!menu.targetWindow
      text: dockWindow.tr("opacity")
      submenu: true
      submenuBefore: dockWindow.submenuBefore
      highlighted: dockWindow.openSubmenu === "opacity"
      onHoveredChanged: if (hovered) dockWindow.openSubmenu = "opacity"
      onTriggered: dockWindow.openSubmenu = "opacity"
    }

    PopupMenuRow {
      id: moveWorkspaceRow
      visible: !dockWindow.settingsMenu && menu.running && !!menu.targetWindow
      text: dockWindow.tr("moveToWorkspace")
      submenu: true
      submenuBefore: dockWindow.submenuBefore
      highlighted: dockWindow.openSubmenu === "workspace"
      onHoveredChanged: if (hovered) dockWindow.openSubmenu = "workspace"
      onTriggered: dockWindow.openSubmenu = "workspace"
    }

    PopupMenuRow {
      id: moveMonitorRow
      visible: !dockWindow.settingsMenu && menu.running && !!menu.targetWindow && Hyprland.monitors.values.length > 1
      text: dockWindow.tr("moveToMonitor")
      submenu: true
      submenuBefore: dockWindow.submenuBefore
      highlighted: dockWindow.openSubmenu === "monitor"
      onHoveredChanged: if (hovered) dockWindow.openSubmenu = "monitor"
      onTriggered: dockWindow.openSubmenu = "monitor"
    }

    Rectangle {
      visible: !dockWindow.settingsMenu && menu.running && !!menu.targetWindow
      width: parent.width
      height: 1
      color: Util.alpha(Commons.Color.popups.text, 0.14)
    }

    PopupMenuRow {
      visible: menu.hasEntry && menu.running
      text: Commons.I18n.t("dock.newWindow")
      onHoveredChanged: if (hovered) dockWindow.openSubmenu = ""
      onTriggered: {
        dockWindow.dock.launch(menu.item)
        dockWindow.closeMenu()
      }
    }

    PopupMenuRow {
      visible: menu.hasEntry
      text: menu.item && menu.item.pinned ? Commons.I18n.t("dock.removeFromDock") : Commons.I18n.t("dock.keepInDock")
      onHoveredChanged: if (hovered) dockWindow.openSubmenu = ""
      onTriggered: {
        dockWindow.dock.setPinned(menu.item.key, !menu.item.pinned)
        dockWindow.closeMenu()
      }
    }

    PopupMenuRow {
      visible: menu.running
      text: Commons.I18n.t("dock.quit")
      onHoveredChanged: if (hovered) dockWindow.openSubmenu = ""
      onTriggered: {
        dockWindow.dock.quit(menu.item)
        dockWindow.closeMenu()
      }
    }
  }
}
