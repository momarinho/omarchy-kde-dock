import QtQuick
import Quickshell.Hyprland
import qs.Commons

Item {
  id: edgeTrigger

  property var dockWindow: null
  property Item bodyItem: null
  readonly property alias hovered: edgeHover.hovered

  readonly property int margin: Math.round((dockWindow.slotSize + dockWindow.gap) / 2)
  readonly property int depth: dockWindow.tucked ? (dockWindow.gap + Style.spacing.xxs) * 2 : dockWindow.gap + dockWindow.slotSize + margin
  readonly property int length: dockWindow.extend
    ? (dockWindow.vertical ? dockWindow.height : dockWindow.width)
    : (dockWindow.vertical ? bodyItem.height : bodyItem.width) + margin * 2

  x: dockWindow.position === "left" ? 0 : dockWindow.position === "right" ? dockWindow.width - depth : (dockWindow.extend ? 0 : bodyItem.x - margin)
  y: dockWindow.position === "top" ? 0 : dockWindow.position === "bottom" ? dockWindow.height - depth : (dockWindow.extend ? 0 : bodyItem.y - margin)
  width: dockWindow.vertical ? depth : length
  height: dockWindow.vertical ? length : depth

  HoverHandler {
    id: edgeHover
    onHoveredChanged: {
      if (hovered) {
        if (dockWindow.dock && (dockWindow.dock.visibility === "dodge" || dockWindow.dock.visibility === "dodge-active")) Hyprland.refreshToplevels()
        dockWindow.revealed = true
      } else {
        dockWindow.restartHideTimer()
      }
    }
  }}
