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

hl.on("window.fullscreen", function(window)
  if window and window.floating and (window.fullscreen or 0) == 1 and window.address then
    hl.exec_cmd(kde_max_cmd .. " " .. window.address)
  end
end)

hl.on("window.destroy", function(window)
  if window and window.address then
    os.remove(kde_max_state .. "/" .. window.address .. ".json")
  end
end)

-- Add a KDE-style "Keep above others" (pin) button to hyprbars titlebars.
if hl.plugin and hl.plugin.hyprbars and hl.plugin.hyprbars.add_button then
  local kde_pin_cmd = (os.getenv("HOME") or "") .. "/.local/bin/kde-pin"
  local fg_color = hl.get_config("plugin.hyprbars.col.text")
  if type(fg_color) ~= "string" or not fg_color:match("^rgba?%(") and not fg_color:match("^0x") then
    fg_color = "rgba(e0e0e0ff)"
  end
  hl.plugin.hyprbars.add_button({
    bg_color = "rgba(00000000)",
    fg_color = fg_color,
    size = 20,
    icon = "▲",
    shape = "",
    action = kde_pin_cmd .. " %WINDOW%",
  })
end
