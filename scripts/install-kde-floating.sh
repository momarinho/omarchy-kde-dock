#!/usr/bin/env bash
set -euo pipefail

PLUGIN_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HYPR_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/hypr"
TARGET_LUA="$HYPR_DIR/kde-floating.lua"
MAXIMIZE_LUA="$HYPR_DIR/kde-maximize.lua"
HYPRLAND_LUA="$HYPR_DIR/hyprland.lua"

mkdir -p "$HYPR_DIR"
cp "$PLUGIN_DIR/hypr/kde-floating.lua" "$TARGET_LUA"
cp "$PLUGIN_DIR/hypr/kde-maximize.lua" "$MAXIMIZE_LUA"

if [[ -f "$HYPRLAND_LUA" ]]; then
  if ! grep -q 'require("hypr\.kde-floating")' "$HYPRLAND_LUA"; then
    printf '\n-- Optional KDE-style floating preset (from omarchy-kde-dock)\nrequire("hypr.kde-floating")\n' >> "$HYPRLAND_LUA"
  fi
  if ! grep -q 'require("hypr\.kde-maximize")' "$HYPRLAND_LUA"; then
    printf 'require("hypr.kde-maximize")\n' >> "$HYPRLAND_LUA"
  fi
else
  echo "Aviso: $HYPRLAND_LUA não encontrado; adicione require(\"hypr.kde-floating\") e require(\"hypr.kde-maximize\") manualmente." >&2
fi

if command -v hyprctl >/dev/null 2>&1; then
  hyprctl reload
fi

echo "Presets KDE floating e kde-maximize instalados em $HYPR_DIR"
