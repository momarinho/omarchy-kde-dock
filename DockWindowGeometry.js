.pragma library

function windowOrigin(monitor, screen, position, windowWidth, windowHeight) {
  var reserved = monitor && monitor.lastIpcObject && monitor.lastIpcObject.reserved ? monitor.lastIpcObject.reserved : [0, 0, 0, 0]
  var left = reserved[0] || 0, top = reserved[1] || 0, right = reserved[2] || 0, bottom = reserved[3] || 0
  var x = position === "right" ? screen.width - right - windowWidth : left
  var y = position === "bottom" ? screen.height - bottom - windowHeight : top
  return { x: x, y: y }
}

function isOverlapped(dock, monitor, workspaceId, position, vertical, extend, windowWidth, windowHeight, slotSize, gap, body, originPt, toplevels, rectsOverlapFn) {
  if (!dock || (dock.visibility !== "dodge" && dock.visibility !== "dodge-active") || !monitor) return false
  var activeOnly = dock.visibility === "dodge-active"
  var monIpc = monitor.lastIpcObject
  var mx = monIpc && typeof monIpc.x === "number" ? monIpc.x : 0
  var my = monIpc && typeof monIpc.y === "number" ? monIpc.y : 0
  var thickness = slotSize + gap
  var dockRect
  if (vertical) {
    dockRect = {
      x: mx + originPt.x + (position === "right" ? windowWidth - thickness : 0),
      y: my + originPt.y + (extend ? 0 : body.restY),
      w: thickness,
      h: extend ? windowHeight : body.height
    }
  } else {
    dockRect = {
      x: mx + originPt.x + (extend ? 0 : body.restX),
      y: my + originPt.y + (position === "bottom" ? windowHeight - thickness : 0),
      w: extend ? windowWidth : body.width,
      h: thickness
    }
  }

  var special = monIpc && monIpc.specialWorkspace ? monIpc.specialWorkspace : null
  var specialId = special && typeof special.id === "number" && special.id !== 0 ? special.id : 0
  var specialName = special && special.name ? String(special.name) : ""

  for (var i = 0; i < toplevels.length; i++) {
    var tl = toplevels[i]
    if (!tl.workspace) continue
    var onActive = tl.workspace.id === workspaceId
    var onSpecial = (specialName !== "" && String(tl.workspace.name || "") === specialName)
      || (specialId !== 0 && tl.workspace.id === specialId)
    if (!onActive && !onSpecial) continue
    var ipc = tl.lastIpcObject
    if (!ipc || ipc.mapped === false || ipc.hidden || !ipc.at || !ipc.size) continue
    if (activeOnly) {
      var isActive = (tl.wayland && tl.wayland.activated) || ipc.focusHistoryID === 0
      if (!isActive) continue
    }
    var winRect = { x: ipc.at[0], y: ipc.at[1], w: ipc.size[0], h: ipc.size[1] }
    if (rectsOverlapFn(dockRect, winRect)) return true
  }
  return false
}

function popupX(position, gap, windowWidth, bodyX, bodyWidth, centerX, popupWidth) {
  if (position === "left") return bodyX + bodyWidth + gap
  if (position === "right") return bodyX - gap - popupWidth
  return Math.max(gap, Math.min(windowWidth - popupWidth - gap, centerX - popupWidth / 2))
}

function popupY(position, gap, windowHeight, bodyY, bodyHeight, centerY, popupHeight) {
  if (position === "top") return bodyY + bodyHeight + gap
  if (position === "bottom") return bodyY - gap - popupHeight
  return Math.max(gap, Math.min(windowHeight - popupHeight - gap, centerY - popupHeight / 2))
}

function submenuX(position, gap, windowWidth, menuX, menuWidth, borderWidth, rtl, popupWidth) {
  var after = menuX + menuWidth - borderWidth
  var before = menuX - popupWidth + borderWidth
  if (position === "left") return after
  if (position === "right") return before
  if (rtl) return before >= gap ? before : after
  return after + popupWidth <= windowWidth - gap ? after : before
}

function submenuY(position, gap, windowHeight, bodyY, bodyHeight, menuY, menuColumnY, rowY, popupTopInset, popupHeight) {
  var top = menuY + menuColumnY + rowY - popupTopInset
  var low = position === "top" ? bodyY + bodyHeight + gap : gap
  var high = position === "bottom" ? bodyY - gap - popupHeight : windowHeight - popupHeight - gap
  return Math.max(low, Math.min(high, top))
}
