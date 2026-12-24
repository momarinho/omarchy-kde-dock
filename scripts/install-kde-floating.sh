#!/usr/bin/env bash
set -euo pipefail

PLUGIN_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
HYPR_DIR="$CONFIG_DIR/hypr"
OMARCHY_PLUGINS_DIR="$CONFIG_DIR/omarchy/plugins"
BIN_DIR="$HOME/.local/bin"
HYPRLAND_LUA="$HYPR_DIR/hyprland.lua"

mkdir -p "$HYPR_DIR" "$BIN_DIR" "$OMARCHY_PLUGINS_DIR"

cp "$PLUGIN_DIR/hypr/kde-floating.lua" "$HYPR_DIR/kde-floating.lua"
cp "$PLUGIN_DIR/hypr/window-state.lua" "$HYPR_DIR/window-state.lua"

for script in kde-maximize kde-quicktile kde-edgesnap kde-unminimize; do
  install -m 0755 "$PLUGIN_DIR/scripts/$script" "$BIN_DIR/$script"
done

for companion in mateus.alttab mateus.snappreview; do
  if [[ -d "$PLUGIN_DIR/plugins/$companion" ]]; then
    rm -rf "$OMARCHY_PLUGINS_DIR/$companion"
    cp -r "$PLUGIN_DIR/plugins/$companion" "$OMARCHY_PLUGINS_DIR/$companion"
  fi
done

if [[ -f "$HYPRLAND_LUA" ]]; then
  # Ensure window-state loads BEFORE kde-floating so destroy reads pre-snap geometry first.
  if ! grep -q 'require("hypr\.window-state")' "$HYPRLAND_LUA"; then
    printf '\n-- Remember floating window size/position (from omarchy-kde-dock)\nrequire("hypr.window-state")\n' >> "$HYPRLAND_LUA"
  fi
  if ! grep -q 'require("hypr\.kde-floating")' "$HYPRLAND_LUA"; then
    printf '\n-- Optional KDE-style floating preset (from omarchy-kde-dock)\nrequire("hypr.kde-floating")\n' >> "$HYPRLAND_LUA"
  fi
else
  echo "Aviso: $HYPRLAND_LUA não encontrado; adicione require(\"hypr.window-state\") antes de require(\"hypr.kde-floating\") manualmente." >&2
fi

if command -v hyprctl >/dev/null 2>&1; then
  hyprctl reload
fi

echo "Preset KDE floating instalado em $HYPR_DIR/{window-state,kde-floating}.lua"
echo "Scripts instalados em $BIN_DIR/kde-{maximize,quicktile,edgesnap,unminimize}"
echo "Plugins copiados para $OMARCHY_PLUGINS_DIR/{mateus.alttab,mateus.snappreview}"
echo "Para ativar os plugins: omarchy plugin enable mateus.alttab && omarchy plugin enable mateus.snappreview && omarchy restart shell"
echo "Veja o README para o trecho completo de bindings.lua e looknfeel.lua (Alt_R não é tocado para preservar Superwhisper)."
