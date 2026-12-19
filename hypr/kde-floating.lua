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

-- Newly opened floating windows inherit KDE-style maximize if another window
-- on the same workspace is already KDE-maximized (each remains independent).
hl.on("window.open", function(window)
  if not window or not window.floating or not window.address or not window.workspace then
    return
  end
  local ws_id = window.workspace.id
  if not ws_id or ws_id < 1 then
    return
  end
  for _, other in ipairs(hl.get_workspace_windows(tostring(ws_id))) do
    if other.address ~= window.address and is_kde_maximized(other.address) then
      hl.exec_cmd(string.format("sh -c 'sleep 0.08; %q %q'", kde_max_cmd, window.address))
      return
    end
  end
end)

hl.on("window.destroy", function(window)
  if window and window.address then
    os.remove(kde_max_state .. "/" .. window.address .. ".json")
  end
end)
