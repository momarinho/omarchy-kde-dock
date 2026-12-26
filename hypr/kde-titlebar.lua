-- Add KDE-style "Keep above others" (▲) and "Window operations menu" (⋮)
-- buttons to hyprbars titlebars. Loaded AFTER require("default.hypr.toggles")
-- so they land to the left of minimize (⋮ ▲ − □ ◫ ×) and match the theme color.
if hl.plugin and hl.plugin.hyprbars and hl.plugin.hyprbars.add_button then
  local kde_pin_cmd = (os.getenv("HOME") or "") .. "/.local/bin/kde-pin"
  local raw = tostring(hl.get_config("plugin.hyprbars.col.text") or "")
  local a, r, g, b = raw:match("^0[xX](%x%x)(%x%x)(%x%x)(%x%x)$")
  local fg_color = a and string.format("rgba(%s%s%s%s)", r, g, b, a) or "rgba(e0e0e0ff)"

  -- Right-most custom button added first so final order is: ⋮ ▲ − □ ◫ ×
  hl.plugin.hyprbars.add_button({
    bg_color = "rgba(00000000)",
    fg_color = fg_color,
    size = 20,
    icon = "▲",
    shape = "",
    action = kde_pin_cmd .. " %WINDOW%",
  })

  hl.plugin.hyprbars.add_button({
    bg_color = "rgba(00000000)",
    fg_color = fg_color,
    size = 20,
    icon = "⋮",
    shape = "",
    action = "omarchy-shell -q mateus.windowmenu openFor %WINDOW%",
  })
end
