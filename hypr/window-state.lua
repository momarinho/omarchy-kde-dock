-- Remember floating window size and position per app class across restarts (KDE-style).
-- Reads pre-snap original geometry from kde-maximize/kde-quicktile state when present
-- so closing a maximized or half-tiled window remembers its true floating geometry.

local home = os.getenv("HOME") or ""
local state_home = os.getenv("XDG_STATE_HOME") or (home .. "/.local/state")
local state_dir = state_home .. "/hypr-window-state"
local state_file = state_dir .. "/windows.tsv"
local max_state_dir = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/kde-maximize"

local SKIP_CLASSES = {
  ["org.omarchy.agent"] = true,
  ["org.omarchy.ciel"] = true,
  ["omarchy-menu"] = true,
  ["org.gnome.Calculator"] = false,
}

local saved = {}

local function sanitize_key(s)
  if type(s) ~= "string" then return "" end
  return (s:gsub("[\t\r\n]", " "))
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
    if e and e.w and e.h and e.w >= 120 and e.h >= 100 then
      f:write(string.format("%s\t%s\t%d\t%d\t%d\t%d\n",
        sanitize_key(cls), sanitize_key(e.mon or ""),
        math.floor(e.x), math.floor(e.y), math.floor(e.w), math.floor(e.h)))
    end
  end
  f:close()
  os.rename(tmp, state_file)
end

local function has_tag(window, prefix)
  local tags = window and window.tags
  if type(tags) ~= "table" then return false end
  for _, tag in ipairs(tags) do
    if type(tag) == "string" and (tag == prefix or tag == prefix .. "*") then
      return true
    end
  end
  return false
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
  local r = monitor.reserved or {}
  local left = r.left or r[1] or 0
  local top = r.top or r[2] or 0
  local right = r.right or r[3] or 0
  local bottom = r.bottom or r[4] or 0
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
  if x and y and w and h and w >= 120 and h >= 100 then
    return { x = x, y = y, w = w, h = h }
  end
  return nil
end

local function should_track(window)
  if not window or not window.floating then return false end
  if (window.fullscreen or 0) >= 2 then return false end
  local cls = window.class
  if not cls or cls == "" or SKIP_CLASSES[cls] then return false end
  if cls:match("^WebcamOverlay%-") then return false end
  if has_tag(window, "pip") then return false end
  local ws = window.workspace
  if not ws or not ws.id or ws.id < 1 then return false end
  return true
end

local function count_same_class_on_ws(cls, ws_id, exclude_addr)
  local count = 0
  for _, w in ipairs(hl.get_windows()) do
    if w and w.class == cls and w.address ~= exclude_addr and w.workspace and w.workspace.id == ws_id then
      count = count + 1
    end
  end
  return count
end

load_state()

hl.on("window.open", function(window)
  if not should_track(window) then return end
  local cls = sanitize_key(window.class)
  local entry = saved[cls]
  if not entry then return end

  local mon = window.monitor or hl.get_active_monitor()
  local area = usable_area(mon)
  if not area then return end

  local border = hl.get_config("general.border_size") or 0
  local bar_h = 0
  if hl.plugin and hl.plugin.hyprbars and has_tag(window, "omarchy-titlebar") then
    bar_h = hl.get_config("plugin.hyprbars.bar_height") or 30
  end

  local max_w = math.max(120, area.w - border * 2)
  local max_h = math.max(100, area.h - bar_h - border * 2)
  local w = math.min(entry.w, max_w)
  local h = math.min(entry.h, max_h)

  -- Reuse exact position only when on the same monitor; otherwise center nicely.
  local x, y
  local min_x = area.x + border
  local min_y = area.y + bar_h + border
  local max_x = area.x + area.w - w - border
  local max_y = area.y + area.h - h - border

  if mon.name and entry.mon == mon.name and entry.x and entry.y then
    x = math.max(min_x, math.min(entry.x, max_x))
    y = math.max(min_y, math.min(entry.y, max_y))
  else
    x = area.x + math.floor((area.w - w) / 2)
    y = area.y + bar_h + math.floor((area.h - bar_h - h) / 2)
  end

  -- Cascade additional windows of the same app on the same workspace.
  local others = count_same_class_on_ws(window.class, window.workspace.id, window.address)
  if others > 0 then
    local step = 28 * ((others - 1) % 6 + 1)
    x = math.max(min_x, math.min(x + step, max_x))
    y = math.max(min_y, math.min(y + step, max_y))
  end

  hl.dispatch(hl.dsp.window.resize({ x = w, y = h, relative = false, window = window }))
  hl.dispatch(hl.dsp.window.move({ x = x, y = y, relative = false, window = window }))
end)

hl.on("window.destroy", function(window)
  if not should_track(window) then return end
  local cls = sanitize_key(window.class)
  local geom = read_pre_snap_geom(window.address)

  local x, y, w, h
  if geom then
    x, y, w, h = geom.x, geom.y, geom.w, geom.h
  else
    local at = window.at
    local sz = window.size
    if not at or not sz then return end
    x = at.x or at[1]
    y = at.y or at[2]
    w = sz.x or sz[1]
    h = sz.y or sz[2]
  end

  if not x or not y or not w or not h or w < 120 or h < 100 then return end
  local mon_name = (window.monitor and window.monitor.name) or ""

  saved[cls] = { mon = mon_name, x = x, y = y, w = w, h = h }
  save_state()
end)
