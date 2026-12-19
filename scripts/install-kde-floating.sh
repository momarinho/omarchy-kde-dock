#!/usr/bin/env bash
set -euo pipefail

PLUGIN_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HYPR_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/hypr"
BIN_DIR="$HOME/.local/bin"
TARGET_LUA="$HYPR_DIR/kde-floating.lua"
HYPRLAND_LUA="$HYPR_DIR/hyprland.lua"

mkdir -p "$HYPR_DIR" "$BIN_DIR"
cp "$PLUGIN_DIR/hypr/kde-floating.lua" "$TARGET_LUA"
install -m 0755 "$PLUGIN_DIR/scripts/kde-maximize" "$BIN_DIR/kde-maximize"

if [[ -f "$HYPRLAND_LUA" ]]; then
  if ! grep -q 'require("hypr\.kde-floating")' "$HYPRLAND_LUA"; then
    printf '\n-- Optional KDE-style floating preset (from omarchy-kde-dock)\nrequire("hypr.kde-floating")\n' >> "$HYPRLAND_LUA"
  fi
else
  echo "Aviso: $HYPRLAND_LUA não encontrado; adicione require(\"hypr.kde-floating\") manualmente." >&2
fi

if command -v hyprctl >/dev/null 2>&1; then
  hyprctl reload
fi

echo "Preset KDE floating instalado em $TARGET_LUA"
echo "Comando kde-maximize instalado em $BIN_DIR/kde-maximize"
echo "Dica: adicione em ~/.config/hypr/bindings.lua:"
echo '  o.rebind("SUPER + ALT + F", "Maximize window (KDE-style)", "kde-maximize")'
