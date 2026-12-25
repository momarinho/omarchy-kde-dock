-- Add a KDE-style "Keep above others" (pin) button to hyprbars titlebars.
-- Loaded AFTER require("default.hypr.toggles") so it lands to the left of
-- minimize (▲ − □ ◫ ×) and picks up the theme's foreground color.
if hl.plugin and hl.plugin.hyprbars and hl.plugin.hyprbars.add_button then
  local kde_pin_cmd = (os.getenv("HOME") or "") .. "/.local/bin/kde-pin"
  local raw = tostring(hl.get_config("plugin.hyprbars.col.text") or "")
  local a, r, g, b = raw:match("^0[xX](%x%x)(%x%x)(%x%x)(%x%x)$")
  local fg_color = a and string.format("rgba(%s%s%s%s)", r, g, b, a) or "rgba(e0e0e0ff)"

  hl.plugin.hyprbars.add_button({
    bg_color = "rgba(00000000)",
    fg_color = fg_color,
    size = 20,
    icon = "▲",
    shape = "",
    action = kde_pin_cmd .. " %WINDOW%",
  })
end
