import QtQuick
import Quickshell.Hyprland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "DockModel.js" as DockModel

BorderSurface {
  id: submenu

  property var dockWindow: null
  property var menuSurface: null

  // Wide enough for its longest choice with its tick, which a translation
  // can make longer than any in English: of the choices showing, or of every
  // submenu's.
  function widestOf(showing) {
    var width = 0
    for (var i = 0; i < submenuColumn.children.length; i++) {
      var choice = submenuColumn.children[i]
      if ((choice.visible || !showing) && choice.contentWidth > width) width = choice.contentWidth
    }
    return width
  }
  readonly property Item row: menuSurface ? menuSurface.rowForSubmenu(dockWindow.openSubmenu) : null

  visible: menuSurface.visible && !!row && (dockWindow.settingsMenu || dockWindow.openSubmenu === "workspace" || dockWindow.openSubmenu === "quickTile" || dockWindow.openSubmenu === "opacity" || dockWindow.openSubmenu === "monitor")
  width: Math.max(Style.space(140), Math.ceil(widestOf(true))) + padding * 2
  height: submenuColumn.implicitHeight + padding * 2
  x: dockWindow.submenuX(submenu)
  y: dockWindow.submenuY(row, submenu)
  radius: Style.cornerRadius
  color: Commons.Color.popups.background
  borderSpec: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, Style.normalBorderWidth)
  padding: Style.spacing.sm

  Column {
    id: submenuColumn
    x: submenu.contentLeftInset
    y: submenu.contentTopInset
    width: submenu.width - submenu.contentLeftInset - submenu.contentRightInset

    Repeater {
      model: [["top", Commons.I18n.t("dock.positionTop")], ["bottom", Commons.I18n.t("dock.positionBottom")], ["left", Commons.I18n.t("dock.positionLeft")], ["right", Commons.I18n.t("dock.positionRight")]]

      // Each row acts, then closes the menu: the actions read its item.
      delegate: PopupMenuRow {
        required property var modelData

        // The bar's edge is no place for the dock, so it isn't offered.
        visible: dockWindow.openSubmenu === "position" && modelData[0] !== dockWindow.barEdge
        text: modelData[1]
        checked: dockWindow.position === modelData[0]
        onTriggered: {
          if (modelData[0] !== dockWindow.position) dockWindow.moveTo(modelData[0])
          dockWindow.closeMenu()
        }
      }
    }

    Repeater {
      model: [["dwindle", Commons.I18n.t("dock.layoutTiling")], ["floating", Commons.I18n.t("dock.layoutFloating")], ["scrolling", Commons.I18n.t("dock.layoutScrolling")]]

      delegate: PopupMenuRow {
        required property var modelData

        visible: dockWindow.openSubmenu === "layout"
        text: modelData[1]
        // The layout of the workspace being looked at, which picking one
        // switches along with the default.
        checked: !!dockWindow.dock && (dockWindow.dock.modes[dockWindow.workspaceId] || "dwindle") === modelData[0]
        onTriggered: {
          dockWindow.setLayout(modelData[0])
          dockWindow.closeMenu()
        }
      }
    }

    Repeater {
      model: [["always", Commons.I18n.t("dock.visibilityAlways")], ["first-app", Commons.I18n.t("dock.visibilityFirstApp")], ["dodge", dockWindow.tr("dodgeWindows")], ["dodge-active", dockWindow.tr("dodgeActive")], ["hidden", Commons.I18n.t("dock.visibilityHidden")]]

      delegate: PopupMenuRow {
        required property var modelData

        visible: dockWindow.openSubmenu === "visibility"
        text: modelData[1]
        checked: !!dockWindow.dock && dockWindow.dock.visibility === modelData[0]
        onTriggered: {
          if (modelData[0] === "dodge" || modelData[0] === "dodge-active") {
            if (dockWindow.dock) dockWindow.dock.setDockOption("visibility", modelData[0])
          } else {
            Util.execDetached("omarchy-dock visibility " + modelData[0])
          }
          dockWindow.closeMenu()
        }
      }
    }

    Repeater {
      model: [
        ["auto", Commons.I18n.t("dock.backgroundAuto")],
        ["glassy", Commons.I18n.t("dock.backgroundGlassy")],
        ["opaque", dockWindow.tr("backgroundOpaque")],
        ["none", Commons.I18n.t("dock.backgroundClear")]
      ]

      delegate: PopupMenuRow {
        required property var modelData

        visible: dockWindow.openSubmenu === "background"
        text: modelData[1]
        checked: !!dockWindow.dock && dockWindow.dock.background === modelData[0]
        onTriggered: {
          if (modelData[0] === "opaque") {
            if (dockWindow.dock) dockWindow.dock.setDockOption("background", "opaque")
            Util.execDetached("omarchy-dock sync-glass")
          } else {
            Util.execDetached("omarchy-dock background " + modelData[0])
          }
          dockWindow.closeMenu()
        }
      }
    }

    Repeater {
      model: [["center", dockWindow.tr("alignCenter")], ["start", dockWindow.tr("alignStart")], ["end", dockWindow.tr("alignEnd")]]

      delegate: PopupMenuRow {
        required property var modelData

        visible: dockWindow.openSubmenu === "align"
        text: modelData[1]
        checked: dockWindow.align === modelData[0]
        onTriggered: {
          if (dockWindow.dock) dockWindow.dock.setDockOption("align", modelData[0])
          dockWindow.closeMenu()
        }
      }
    }

    Repeater {
      model: [["small", dockWindow.tr("iconSmall")], ["medium", dockWindow.tr("iconMedium")], ["large", dockWindow.tr("iconLarge")]]

      delegate: PopupMenuRow {
        required property var modelData

        visible: dockWindow.openSubmenu === "iconSize"
        text: modelData[1]
        checked: !!dockWindow.dock && dockWindow.dock.iconSize === modelData[0]
        onTriggered: {
          if (dockWindow.dock) dockWindow.dock.setDockOption("iconSize", modelData[0])
          dockWindow.closeMenu()
        }
      }
    }

    Repeater {
      model: dockWindow.openSubmenu === "quickTile"
        ? [
            ["snap-left", dockWindow.tr("tileLeft")],
            ["snap-right", dockWindow.tr("tileRight")],
            ["snap-top_left", dockWindow.tr("tileTopLeft")],
            ["snap-bottom_left", dockWindow.tr("tileBottomLeft")],
            ["snap-top_right", dockWindow.tr("tileTopRight")],
            ["snap-bottom_right", dockWindow.tr("tileBottomRight")],
            ["snap-max", dockWindow.tr("tileMax")],
            ["down", dockWindow.tr("tileRestore")]
          ]
        : []

      delegate: PopupMenuRow {
        required property var modelData

        visible: dockWindow.openSubmenu === "quickTile"
        text: modelData[1]
        onTriggered: {
          if (dockWindow.dock && menuSurface.targetWindow) dockWindow.dock.quickTileWindow(menuSurface.targetWindow, modelData[0])
          dockWindow.closeMenu()
        }
      }
    }

    Repeater {
      model: dockWindow.openSubmenu === "opacity" ? DockModel.OPACITY_PRESETS : []

      delegate: PopupMenuRow {
        required property var modelData

        visible: dockWindow.openSubmenu === "opacity"
        text: Math.round(Number(modelData) * 100) + "%"
        onTriggered: {
          if (dockWindow.dock && menuSurface.targetWindow) dockWindow.dock.setWindowOpacity(menuSurface.targetWindow, Number(modelData))
          dockWindow.closeMenu()
        }
      }
    }

    Repeater {
      model: dockWindow.openSubmenu === "workspace"
        ? DockModel.monitorWorkspaceChoices(
            menuSurface.targetWindow && menuSurface.targetWindow.workspaceId >= 1 ? menuSurface.targetWindow.workspaceId : dockWindow.workspaceId,
            Hyprland.workspaces.values.map(function(ws) { return ws.id })
          )
        : []

      delegate: PopupMenuRow {
        required property var modelData

        visible: dockWindow.openSubmenu === "workspace"
        text: dockWindow.tr("workspaceN").replace("%1", String(modelData.label))
        checked: !!(menuSurface.targetWindow && menuSurface.targetWindow.workspaceId === modelData.id)
        onTriggered: {
          if (dockWindow.dock && menuSurface.targetWindow) dockWindow.dock.moveWindowToWorkspace(menuSurface.targetWindow, modelData.id)
          dockWindow.closeMenu()
        }
      }
    }

    Repeater {
      model: dockWindow.openSubmenu === "monitor" ? Hyprland.monitors.values : []

      delegate: PopupMenuRow {
        required property var modelData

        visible: dockWindow.openSubmenu === "monitor"
        text: String(modelData.name || "")
        checked: !!(menuSurface.targetWindow && menuSurface.targetWindow.monitorId === modelData.id)
        onTriggered: {
          if (dockWindow.dock && menuSurface.targetWindow) dockWindow.dock.moveWindowToMonitor(menuSurface.targetWindow, modelData.name)
          dockWindow.closeMenu()
        }
      }
    }
  }
}
