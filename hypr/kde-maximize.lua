-- KDE-style window maximize via resize (does NOT set fullscreen = 1).
-- Keeps titlebars, avoids Omarchy's unmaximize_others() hook, respects both
-- the bar and the dock (via monitor.reserved), and tracks saved geometry per
-- window address so each window maximizes and restores independently.
--
-- Load from ~/.config/hypr/hyprland.lua:
--   require("hypr.kde-maximize")
-- Bind in ~/.config/hypr/bindings.lua:
--   o.bind("SUPER + M", "Maximize window (KDE-style)", function() o.kde_maximize_toggle() end)

local saved = {}
local TOLERANCE = 8

local function usable_area(monitor)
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

local function has_titlebar(window)
  if not (hl.plugin and hl.plugin.hyprbars) then
    return false
  end
  local tags = window.tags or {}
  for _, tag in ipairs(tags) do
    if tostring(tag):match("^omarchy%-titlebar%*?$") then
      return true
    end
  end
  return false
end

local function find_window(address)
  if not address or address == "" then
    return hl.get_active_window()
  end
  local target = address
  if not target:match("^0x") then target = "0x" .. target end
  for _, win in ipairs(hl.get_windows()) do
    if win.address == target then
      return win
    end
  end
  return nil
end

local function target_geometry(window, monitor)
  local area = usable_area(monitor)
  local bar_h = has_titlebar(window) and (tonumber(hl.get_config("plugin.hyprbars.bar_height")) or 30) or 0
  local border = tonumber(hl.get_config("general.border_size")) or 0
  return {
    x = area.x + border,
    y = area.y + bar_h + border,
    width = math.max(100, area.width - border * 2),
    height = math.max(100, area.height - bar_h - border * 2),
  }
end

local function close_to(a, b)
  return math.abs(a - b) <= TOLERANCE
end

local function is_maximized(window, target)
  return close_to(window.at.x, target.x)
    and close_to(window.at.y, target.y)
    and close_to(window.size.x, target.width)
    and close_to(window.size.y, target.height)
end

local function apply_geometry(window, geom)
  hl.dispatch(hl.dsp.window.resize({ x = geom.width, y = geom.height, relative = false, window = window }))
  hl.dispatch(hl.dsp.window.move({ x = geom.x, y = geom.y, relative = false, window = window }))
end

o.kde_maximize_toggle = function(address)
  local window = find_window(address)
  if not window or not window.address then
    return
  end

  local monitor = window.monitor or hl.get_active_monitor()
  if not monitor or not monitor.width then
    return
  end

  if (window.fullscreen or 0) ~= 0 then
    hl.dispatch(hl.dsp.window.fullscreen({ mode = "maximized", action = "unset", window = window }))
  end

  if not window.floating then
    hl.dispatch(hl.dsp.window.float({ action = "on", window = window }))
  end

  local target = target_geometry(window, monitor)
  local prev = saved[window.address]

  if prev and is_maximized(window, target) then
    saved[window.address] = nil
    apply_geometry(window, prev)
    return
  end

  saved[window.address] = {
    x = window.at.x,
    y = window.at.y,
    width = window.size.x,
    height = window.size.y,
  }
  apply_geometry(window, target)
end

hl.on("window.destroy", function(window)
  if window and window.address then
    saved[window.address] = nil
  end
end)
