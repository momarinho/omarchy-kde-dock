-- Add a KDE-style "Window operations menu" (⋮) button to hyprbars titlebars.
-- Loaded AFTER require("default.hypr.toggles") so it lands to the left of
-- minimize (⋮ − □ ◫ ×) and matches the theme color.
if hl.plugin and hl.plugin.hyprbars and hl.plugin.hyprbars.add_button then
  local raw = tostring(hl.get_config("plugin.hyprbars.col.text") or "")
  local a, r, g, b = raw:match("^0[xX](%x%x)(%x%x)(%x%x)(%x%x)$")
  local fg_color = a and string.format("rgba(%s%s%s%s)", r, g, b, a) or "rgba(e0e0e0ff)"

  hl.plugin.hyprbars.add_button({
    bg_color = "rgba(00000000)",
    fg_color = fg_color,
    size = 20,
    icon = "⋮",
    shape = "",
    action = "omarchy-shell -q mateus.windowmenu openFor %WINDOW%",
  })
end
