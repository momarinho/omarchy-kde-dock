-- Center-first per-workspace cascade and size persistence for floating windows (KDE-style).
-- Keeps Omarchy's workspace-modes.lua untouched by placing tracked floating windows
-- on the first free cascade slot (0 = exact usable center, +36px steps up to slot 3).
-- Reads pre-snap original geometry from kde-maximize/kde-quicktile state when present
-- so closing a maximized or half-tiled window remembers its true floating size.

local home = os.getenv("HOME") or ""
local state_home = os.getenv("XDG_STATE_HOME") or (home .. "/.local/state")
local state_dir = state_home .. "/hypr-window-state"
local state_file = state_dir .. "/windows.tsv"
local max_state_dir = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/kde-maximize"

local CASCADE_STEP = 36
local CASCADE_SLOTS = 4
local SLOT_TOLERANCE = 24
local MIN_W = 120
local MIN_H = 100

local SKIP_CLASSES = {
  ["org.omarchy.agent"] = true,
  ["org.omarchy.ciel"] = true,
  ["omarchy-menu"] = true,
}

local saved = {}
local live_geom = {}

local function sanitize_key(s)
  if type(s) ~= "string" then return "" end
  return (s:gsub("[\t\r\n]", " "))
end

local function has_tag(window, name)
  if not window then return false end
  if o and type(o.has_tag) == "function" then
    return o.has_tag(window, name)
  end
  local tags = window.tags
  if type(tags) ~= "table" then return false end
  for _, tag in ipairs(tags) do
    if type(tag) == "string" and (tag == name or tag == name .. "*") then
      return true
    end
  end
  return false
end

local function load_state()
  saved = {}
  local f = io.open(state_file, "r")
  if not f then return end
  for line in f:lines() do
    local cls, mon_name, x, y, w, h = line:match("^([^\t]+)\t([^\t]*)\t(-?%d+)\t(-?%d+)\t(%d+)\t(%d+)$")
    if cls and cls ~= "" then
      saved[cls] = {
        mon = mon_name,
        x = tonumber(x),
        y = tonumber(y),
        w = tonumber(w),
        h = tonumber(h),
      }
    end
  end
  f:close()
end

local function save_state()
  os.execute("mkdir -p " .. string.format("%q", state_dir))
  local tmp = state_file .. ".tmp"
  local f = io.open(tmp, "w")
  if not f then return end
  local keys = {}
  for cls in pairs(saved) do
    keys[#keys + 1] = cls
  end
  table.sort(keys)
  for _, cls in ipairs(keys) do
    local e = saved[cls]
    if e and e.w and e.h and e.w >= MIN_W and e.h >= MIN_H then
      f:write(string.format("%s\t%s\t%d\t%d\t%d\t%d\n",
        sanitize_key(cls), sanitize_key(e.mon or ""),
        math.floor(e.x or 0), math.floor(e.y or 0), math.floor(e.w), math.floor(e.h)))
    end
  end
  f:close()
  os.rename(tmp, state_file)
end

local function usable_area(monitor)
  if not monitor or not monitor.width or not monitor.scale or monitor.scale <= 0 then
    return nil
  end
  local width = math.floor(monitor.width / monitor.scale + 0.5)
  local height = math.floor(monitor.height / monitor.scale + 0.5)
  if (monitor.transform or 0) % 2 == 1 then
    width, height = height, width
  end
  local r = monitor.reserved
  local left = (r and r.left) or 0
  local top = (r and r.top) or 0
  local right = (r and r.right) or 0
  local bottom = (r and r.bottom) or 0
  return {
    x = (monitor.x or 0) + left,
    y = (monitor.y or 0) + top,
    w = width - left - right,
    h = height - top - bottom,
  }
end

local function read_pre_snap_geom(addr)
  if not addr or addr == "" then return nil end
  local f = io.open(max_state_dir .. "/" .. addr .. ".json", "r")
  if not f then return nil end
  local content = f:read("*a")
  f:close()
  if not content then return nil end
  local x = tonumber(content:match('"x"%s*:%s*(-?%d+)'))
  local y = tonumber(content:match('"y"%s*:%s*(-?%d+)'))
  local w = tonumber(content:match('"w"%s*:%s*(%d+)'))
  local h = tonumber(content:match('"h"%s*:%s*(%d+)'))
  if x and y and w and h and w >= MIN_W and h >= MIN_H then
    return { x = x, y = y, w = w, h = h }
  end
  return nil
end

local function is_tracked_class(window)
  if not window then return false end
  local cls = window.class
  if not cls or cls == "" or SKIP_CLASSES[cls] then return false end
  if cls:match("^WebcamOverlay%-") then return false end
  if has_tag(window, "pip") then return false end
  return true
end

local function should_track(window)
  if not is_tracked_class(window) then return false end
  if not window.floating then return false end
  if (window.fullscreen or 0) >= 2 then return false end
  local ws = window.workspace
  if not ws or not ws.id or ws.id < 1 then return false end
  return true
end

local function record_live_geom(window)
  if not should_track(window) or not window.address then return end
  local at = window.at
  local sz = window.size
  if not at or not sz then return end
  local x, y = at.x, at.y
  local w, h = sz.x, sz.y
  if not x or not y or not w or not h or w < MIN_W or h < MIN_H then return end
  live_geom[window.address] = {
    cls = sanitize_key(window.class),
    mon = (window.monitor and window.monitor.name) or "",
    x = math.floor(x),
    y = math.floor(y),
    w = math.floor(w),
    h = math.floor(h),
  }
end

local function pick_cascade_position(ws_id, exclude_addr, center_x, center_y, min_x, min_y, max_x, max_y)
  local others = {}
  local ok, ws_windows = pcall(hl.get_workspace_windows, tostring(ws_id))
  if not ok or type(ws_windows) ~= "table" then
    ws_windows = hl.get_windows() or {}
  end

  for _, w in ipairs(ws_windows) do
    if w and w.address ~= exclude_addr and w.floating and (w.fullscreen or 0) < 2
      and not w.pinned and not has_tag(w, "pip")
      and w.workspace and w.workspace.id == ws_id and w.at then
      local ox, oy = w.at.x, w.at.y
      if ox and oy then
        others[#others + 1] = { x = ox, y = oy }
      end
    end
  end

  for slot = 0, CASCADE_SLOTS - 1 do
    local step = slot * CASCADE_STEP
    local cand_x = math.max(min_x, math.min(center_x + step, max_x))
    local cand_y = math.max(min_y, math.min(center_y + step, max_y))
    local occupied = false
    for _, o_pos in ipairs(others) do
      if math.abs(o_pos.x - cand_x) <= SLOT_TOLERANCE and math.abs(o_pos.y - cand_y) <= SLOT_TOLERANCE then
        occupied = true
        break
      end
    end
    if not occupied then
      return cand_x, cand_y
    end
  end

  local fallback_step = (#others % CASCADE_SLOTS) * CASCADE_STEP
  return math.max(min_x, math.min(center_x + fallback_step, max_x)),
         math.max(min_y, math.min(center_y + fallback_step, max_y))
end

local function place_window(window, is_retry)
  if not should_track(window) then return end
  if window.pinned or window.modal then return end

  local sz = window.size
  local cur_w = (sz and sz.x) or 0
  local cur_h = (sz and sz.y) or 0

  if (cur_w == 0 or cur_h == 0) and not is_retry then
    local addr = window.address
    if hl.timer and addr then
      hl.timer(function()
        local w = hl.get_window and hl.get_window("address:" .. addr) or nil
        if w then
          place_window(w, true)
        end
      end, { type = "oneshot", timeout = 15 })
    end
    return
  end

  local mon = window.monitor or hl.get_active_monitor()
  local area = usable_area(mon)
  if not area then return end

  local border = hl.get_config("general.border_size") or 0
  local bar_h = 0
  if hl.plugin and hl.plugin.hyprbars and has_tag(window, "omarchy-titlebar") then
    bar_h = hl.get_config("plugin.hyprbars.bar_height") or 30
  end

  local max_w = math.max(MIN_W, math.floor(area.w - border * 2))
  local max_h = math.max(MIN_H, math.floor(area.h - bar_h - border * 2))

  local cls = sanitize_key(window.class)
  local entry = saved[cls]
  local w, h
  local needs_resize = false

  if entry and entry.w and entry.h and entry.w >= MIN_W and entry.h >= MIN_H then
    w = math.min(math.floor(entry.w), max_w)
    h = math.min(math.floor(entry.h), max_h)
    needs_resize = true
  else
    w = math.floor(cur_w)
    h = math.floor(cur_h)
    if w < MIN_W or h < MIN_H then
      return
    end
    if w > max_w or h > max_h then
      w = math.min(w, max_w)
      h = math.min(h, max_h)
      needs_resize = true
    end
  end

  local min_x = math.floor(area.x + border)
  local min_y = math.floor(area.y + bar_h + border)
  local max_x = math.max(min_x, math.floor(area.x + area.w - w - border))
  local max_y = math.max(min_y, math.floor(area.y + area.h - h - border))

  local center_x = math.floor(area.x + (area.w - w) / 2)
  local center_y = math.floor(area.y + bar_h + (area.h - bar_h - h) / 2)

  local tx, ty = pick_cascade_position(window.workspace.id, window.address, center_x, center_y, min_x, min_y, max_x, max_y)

  if needs_resize then
    hl.dispatch(hl.dsp.window.resize({ x = w, y = h, relative = false, window = window }))
  end
  hl.dispatch(hl.dsp.window.move({ x = tx, y = ty, relative = false, window = window }))

  if window.address then
    live_geom[window.address] = {
      cls = cls,
      mon = (mon and mon.name) or "",
      x = tx,
      y = ty,
      w = w,
      h = h,
    }
  end
end

load_state()

-- Seed cache for already-open floating windows on config load/reload.
for _, w in ipairs(hl.get_windows() or {}) do
  record_live_geom(w)
end

hl.on("window.open", function(window)
  place_window(window, false)
end)

hl.on("window.active", function(window)
  record_live_geom(window)
end)

hl.on("window.move_to_workspace", function(window)
  record_live_geom(window)
end)

hl.on("window.destroy", function(window)
  if not window then return end
  local addr = window.address
  local cached = addr and live_geom[addr] or nil
  if addr then
    live_geom[addr] = nil
  end

  if not is_tracked_class(window) and not cached then return end
  local cls = sanitize_key((window.class and window.class ~= "" and window.class) or (cached and cached.cls) or "")
  if cls == "" then return end

  local geom = read_pre_snap_geom(addr)
  local x, y, w, h
  local mon_name = (window.monitor and window.monitor.name) or (cached and cached.mon) or ""

  if geom then
    x, y, w, h = geom.x, geom.y, geom.w, geom.h
  elseif window.floating and (window.fullscreen or 0) < 2 and window.at and window.size then
    x, y = window.at.x, window.at.y
    w, h = window.size.x, window.size.y
  elseif cached then
    x, y, w, h = cached.x, cached.y, cached.w, cached.h
  end

  if not x or not y or not w or not h or w < MIN_W or h < MIN_H then return end

  saved[cls] = {
    mon = mon_name,
    x = math.floor(x),
    y = math.floor(y),
    w = math.floor(w),
    h = math.floor(h),
  }
  save_state()
end)
