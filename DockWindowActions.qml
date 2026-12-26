import QtQuick
import Quickshell.Hyprland
import qs.Commons
import "DockModel.js" as DockModel

QtObject {
  id: actions

  property var dock: null

  // A window the dock brings forward lands on top of the others, focused; a
  // minimized one first comes back to the workspace in front of the user.
  function bringForward(window) {
    var address = String(window.address || "").trim()
    if (address && address.indexOf("0x") !== 0) address = "0x" + address
    if (!/^0x[0-9a-f]+$/i.test(address)) {
      window.toplevel.activate()
      return
    }
    var target = "window = \"address:" + address + "\""
    if (window.minimized) {
      var monitor = Hyprland.focusedMonitor
      var workspace = monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1
      if (!(workspace >= 1)) return
      // A restored window is simply there again, without animating in.
      Hyprland.dispatch("hl.dsp.window.set_prop({ prop = \"no_anim\", value = \"1\", " + target + " })")
      Hyprland.dispatch("hl.dsp.window.move({ workspace = \"" + workspace + "\", " + target + " })")
      dock.scheduleNoAnimUnset(address)
    }
    Hyprland.dispatch("hl.dsp.focus({ " + target + " })")
    Hyprland.dispatch("hl.dsp.window.alter_zorder({ mode = \"top\", " + target + " })")
  }

  function validAddress(window) {
    if (!window) return ""
    var address = String(window.address || "").trim()
    if (address && address.indexOf("0x") !== 0) address = "0x" + address
    return /^0x[0-9a-f]+$/i.test(address) ? address : ""
  }

  function primaryWindow(item) {
    if (!item || !item.windows || item.windows.length === 0) return null
    for (var i = 0; i < item.windows.length; i++) {
      if (item.windows[i].toplevel && item.windows[i].toplevel.activated) return item.windows[i]
    }
    var monitor = Hyprland.focusedMonitor
    var workspaceId = monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1
    for (var j = 0; j < item.windows.length; j++) {
      if (item.windows[j].workspaceId === workspaceId) return item.windows[j]
    }
    return item.windows[0]
  }

  function togglePinWindow(winData) {
    var addr = actions.validAddress(winData)
    if (!addr) return
    var cmd = 'if [ -x "$HOME/.local/bin/kde-pin" ]; then "$HOME/.local/bin/kde-pin" "$1"; else hyprctl dispatch "hl.dsp.window.float({ action = \\"on\\", window = \\"address:$1\\" })" >/dev/null; hyprctl dispatch "hl.dsp.window.pin({ window = \\"address:$1\\" })" >/dev/null; fi'
    Util.execDetached("sh -c " + Util.shellQuote(cmd) + " _ " + Util.shellQuote(addr))
    Hyprland.refreshToplevels()
    dock.restartToplevelRefresh()
  }

  function toggleMaximizeWindow(winData) {
    var addr = actions.validAddress(winData)
    if (!addr) return
    var cmd = 'if [ -x "$HOME/.local/bin/kde-maximize" ]; then "$HOME/.local/bin/kde-maximize" "$1"; else hyprctl dispatch "hl.dsp.window.fullscreen({ mode = \\"maximized\\", action = \\"toggle\\", window = \\"address:$1\\" })"; fi'
    Util.execDetached("sh -c " + Util.shellQuote(cmd) + " _ " + Util.shellQuote(addr))
    dock.restartToplevelRefresh()
  }

  function minimizeWindow(winData) {
    var addr = actions.validAddress(winData)
    if (!addr) return
    Util.execDetached("omarchy-hyprland-window-minimize " + Util.shellQuote(addr))
  }

  function toggleFloatWindow(winData) {
    var addr = actions.validAddress(winData)
    if (!addr) return
    var target = "window = \"address:" + addr + "\""
    if (winData.pinned) {
      Hyprland.dispatch("hl.dsp.window.pin({ " + target + " })")
    }
    Hyprland.dispatch("hl.dsp.window.float({ action = \"toggle\", " + target + " })")
    Hyprland.refreshToplevels()
    dock.restartToplevelRefresh()
  }

  function moveWindowToWorkspace(winData, wsId) {
    var addr = actions.validAddress(winData)
    var id = Number(wsId)
    if (!addr || !isFinite(id) || Math.floor(id) !== id || id < 1) return
    var target = "window = \"address:" + addr + "\""
    if (winData.pinned) {
      Hyprland.dispatch("hl.dsp.window.pin({ " + target + " })")
    }
    Hyprland.dispatch("hl.dsp.window.move({ workspace = \"" + id + "\", follow = false, " + target + " })")
    Hyprland.refreshToplevels()
    dock.restartToplevelRefresh()
  }

  function toggleFullscreenWindow(winData) {
    var addr = actions.validAddress(winData)
    if (!addr) return
    Hyprland.dispatch("hl.dsp.window.fullscreen({ mode = \"fullscreen\", action = \"toggle\", window = \"address:" + addr + "\" })")
    Hyprland.refreshToplevels()
    dock.restartToplevelRefresh()
  }

  function centerWindow(winData) {
    var addr = actions.validAddress(winData)
    if (!addr) return
    var target = "window = \"address:" + addr + "\""
    if (!winData.floating) {
      Hyprland.dispatch("hl.dsp.window.float({ action = \"on\", " + target + " })")
    }
    Hyprland.dispatch("hl.dsp.window.center({ " + target + " })")
    Hyprland.refreshToplevels()
    dock.restartToplevelRefresh()
  }

  function quickTileWindow(winData, action) {
    var addr = actions.validAddress(winData)
    if (!addr || DockModel.QUICK_TILE_ACTIONS.indexOf(String(action || "")) < 0) return
    var cmd = 'if [ -x "$HOME/.local/bin/kde-quicktile" ]; then "$HOME/.local/bin/kde-quicktile" "$1" "$2"; fi'
    Util.execDetached("sh -c " + Util.shellQuote(cmd) + " _ " + Util.shellQuote(action) + " " + Util.shellQuote(addr))
    dock.restartToplevelRefresh()
  }

  function setWindowOpacity(winData, alpha) {
    var addr = actions.validAddress(winData)
    var val = Number(alpha)
    if (!addr || !isFinite(val) || DockModel.OPACITY_PRESETS.indexOf(val) < 0) return
    var target = "window = \"address:" + addr + "\""
    if (val >= 1) {
      Hyprland.dispatch("hl.dsp.window.set_prop({ prop = \"opacity\", value = \"1\", " + target + " })")
      Hyprland.dispatch("hl.dsp.window.set_prop({ prop = \"opacity_inactive\", value = \"1\", " + target + " })")
    } else {
      var inactive = Math.max(0.5, Number((val - 0.05).toFixed(2)))
      Hyprland.dispatch("hl.dsp.window.set_prop({ prop = \"opaque\", value = \"false\", " + target + " })")
      Hyprland.dispatch("hl.dsp.window.set_prop({ prop = \"opacity\", value = \"" + val + "\", " + target + " })")
      Hyprland.dispatch("hl.dsp.window.set_prop({ prop = \"opacity_inactive\", value = \"" + inactive + "\", " + target + " })")
    }
    Hyprland.refreshToplevels()
    dock.restartToplevelRefresh()
  }

  function moveWindowToMonitor(winData, monitorName) {
    var addr = actions.validAddress(winData)
    var name = String(monitorName || "").trim()
    if (!addr || !/^[A-Za-z0-9._-]+$/.test(name)) return
    var target = "window = \"address:" + addr + "\""
    if (winData.pinned) {
      Hyprland.dispatch("hl.dsp.window.pin({ " + target + " })")
    }
    Hyprland.dispatch("hl.dsp.window.move({ monitor = \"" + name + "\", " + target + " })")
    Hyprland.refreshToplevels()
    dock.restartToplevelRefresh()
  }

  function showDesktop() {
    var cmd = 'if [ -x "$HOME/.local/bin/kde-show-desktop" ]; then "$HOME/.local/bin/kde-show-desktop"; fi'
    Util.execDetached("sh -c " + Util.shellQuote(cmd))
  }

  function openOverview() {
    Util.execDetached("omarchy-shell -q mateus.overview toggle")
  }

  function closeWindow(window) {
    if (!window || !window.toplevel) return
    window.toplevel.close()
  }

  function quit(item) {
    if (!item) return
    var windows = item.windows.slice()
    for (var i = 0; i < windows.length; i++) windows[i].toplevel.close()
  }
}
