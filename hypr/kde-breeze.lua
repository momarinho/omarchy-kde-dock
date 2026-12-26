-- Optional KDE Breeze-inspired visual polish for Hyprland (Omarchy).
-- Loaded AFTER require("default.hypr.toggles") so rounding, shadows, and
-- smooth floating window animations apply cleanly.
hl.config({
  general = {
    extend_border_grab_area = 12,
    hover_icon_on_border = true,
  },
  decoration = {
    rounding = 8,
    rounding_power = 2,
    shadow = {
      enabled = true,
      range = 18,
      render_power = 3,
      offset = { 0, 4 },
      color = "rgba(00000055)",
      color_inactive = "rgba(00000028)",
    },
    dim_inactive = true,
    dim_strength = 0.08,
  },
})

-- Smooth KDE-like floating window open/close/move animations (respects global toggle).
if hl.get_config("animations.enabled") ~= false then
  hl.curve("kdeEaseOut", { type = "bezier", points = { { 0.16, 1 }, { 0.3, 1 } } })
  hl.animation({ leaf = "windowsIn", enabled = true, speed = 2.6, bezier = "kdeEaseOut", style = "popin 92%" })
  hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.6, bezier = "kdeEaseOut", style = "popin 92%" })
  hl.animation({ leaf = "windowsMove", enabled = true, speed = 2.8, bezier = "kdeEaseOut" })
end
