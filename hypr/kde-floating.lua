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
  misc = {
    -- Leave maximized/fullscreen windows as-is when new windows open instead of inheriting maximized state.
    on_focus_under_fullscreen = 0,
  },
})
