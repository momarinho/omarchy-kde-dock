-- Optional KDE-style floating window preset for Hyprland (Omarchy).
-- Copy to ~/.config/hypr/kde-floating.lua and load it from ~/.config/hypr/hyprland.lua with:
--   require("hypr.kde-floating")
-- Or run: ~/.config/omarchy/plugins/mateus.dock/scripts/install-kde-floating.sh

hl.config({
  cursor = {
    -- Keep the mouse pointer where it is when focusing windows or switching workspaces.
    no_warps = true,
    warp_on_change_workspace = 0,
  },
  general = {
    -- Snap floating windows to screen edges and other windows while dragging.
    snap = {
      enabled = true,
      window_gap = 10,
      monitor_gap = 10,
      respect_gaps = true,
    },
  },
})

-- Intercept native maximize (fullscreen == 1) on floating windows and convert it
-- to a KDE-style resize maximize (fullscreen == 0) so the titlebar button (□),
-- double-click, and Super+Alt+F all keep windows maximized behind new windows.
local kde_max_cmd = (os.getenv("HOME") or "") .. "/.local/bin/kde-maximize"
local kde_max_state = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/kde-maximize"

local function is_kde_maximized(addr)
  if not addr or addr == "" then return false end
  local f = io.open(kde_max_state .. "/" .. addr .. ".json", "r")
  if not f then return false end
  f:close()
  return true
end

hl.on("window.fullscreen", function(window)
  if window and window.floating and (window.fullscreen or 0) == 1 and window.address then
    hl.exec_cmd(kde_max_cmd .. " " .. window.address)
  end
end)

-- Newly opened floating windows inherit KDE-style maximize in-process in Lua
-- (0ms, no bash/jq spawn) so they don't pop in small before resizing.
local function kde_usable_area(monitor)
  local scale = monitor.scale or 1
  if scale <= 0 then scale = 1 end
  local width = math.floor(monitor.width / scale)
  local height = math.floor(monitor.height / scale)
  if (monitor.transform or 0) % 2 == 1 then
    width, height = height, width
  end
  local reserved = monitor.reserved or {}
  return {
    x = (monitor.x or 0) + (reserved.left or 0),
    y = (monitor.y or 0) + (reserved.top or 0),
    width = width - (reserved.left or 0) - (reserved.right or 0),
    height = height - (reserved.top or 0) - (reserved.bottom or 0),
  }
end

local function kde_has_titlebar(window)
  if not (hl.plugin and hl.plugin.hyprbars) then return false end
  for _, tag in ipairs(window.tags or {}) do
    if tostring(tag):match("^omarchy%-titlebar%*?$") then return true end
  end
  return false
end

local function kde_save_state(addr, x, y, w, h)
  os.execute("mkdir -p " .. string.format("%q", kde_max_state))
  local f = io.open(kde_max_state .. "/" .. addr .. ".json", "w")
  if f then
    f:write(string.format('{"x":%d,"y":%d,"w":%d,"h":%d}\n', math.floor(x), math.floor(y), math.floor(w), math.floor(h)))
    f:close()
  end
end

local function kde_maximize_now(window, monitor)
  if not monitor or not monitor.width then return end
  local area = kde_usable_area(monitor)
  local bar_h = kde_has_titlebar(window) and (tonumber(hl.get_config("plugin.hyprbars.bar_height")) or 30) or 0
  local border = tonumber(hl.get_config("general.border_size")) or 0
  local tx = area.x + border
  local ty = area.y + bar_h + border
  local tw = math.max(100, area.width - border * 2)
  local th = math.max(100, area.height - bar_h - border * 2)
  local wx = window.at and window.at.x or tx
  local wy = window.at and window.at.y or ty
  local ww = window.size and window.size.x or tw
  local wh = window.size and window.size.y or th
  -- Save a reasonable fallback restore size if Hyprland reports tiny initial bounds.
  if ww < 100 or wh < 100 then
    ww = math.min(1100, math.floor(area.width * 0.64))
    wh = math.min(760, math.floor(area.height * 0.68))
    wx = area.x + math.floor((area.width - ww) / 2)
    wy = area.y + math.floor((area.height - wh) / 2)
  end
  kde_save_state(window.address, wx, wy, ww, wh)
  hl.dispatch(hl.dsp.window.resize({ x = tw, y = th, relative = false, window = window }))
  hl.dispatch(hl.dsp.window.move({ x = tx, y = ty, relative = false, window = window }))
end

hl.on("window.open", function(window)
  if not window or not window.floating or not window.address or not window.workspace then
    return
  end
  local ws_id = window.workspace.id
  if not ws_id or ws_id < 1 then
    return
  end
  for _, other in ipairs(hl.get_workspace_windows(tostring(ws_id))) do
    if other.address ~= window.address and other.floating and is_kde_maximized(other.address) then
      kde_maximize_now(window, window.monitor or other.monitor or hl.get_active_monitor())
      return
    end
  end
end)

hl.on("window.destroy", function(window)
  if window and window.address then
    os.remove(kde_max_state .. "/" .. window.address .. ".json")
  end
end)
