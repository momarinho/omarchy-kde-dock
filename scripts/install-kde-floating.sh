#!/usr/bin/env bash
set -euo pipefail

PLUGIN_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
HYPR_DIR="$CONFIG_DIR/hypr"
OMARCHY_PLUGINS_DIR="$CONFIG_DIR/omarchy/plugins"
BIN_DIR="$HOME/.local/bin"
HYPRLAND_LUA="$HYPR_DIR/hyprland.lua"
BINDINGS_LUA="$HYPR_DIR/bindings.lua"
LOOKNFEEL_LUA="$HYPR_DIR/looknfeel.lua"

WITH_BINDINGS=0
WITH_LOOKNFEEL=0
WITH_BREEZE=0
FLOATING_DEFAULT=0
ENABLE_PLUGINS=0

usage() {
  cat <<'EOF'
Uso: install-kde-floating.sh [opções]

Sem opções: copia window-state.lua, kde-floating.lua, kde-titlebar.lua, kde-breeze.lua,
scripts em ~/.local/bin/, plugins mateus.{alttab,snappreview,windowmenu,desktopmenu,overview}
e ajusta os require() no hyprland.lua.

Opções:
  --with-bindings     Adiciona/atualiza o bloco de atalhos em bindings.lua (com backup)
  --with-looknfeel    Adiciona/atualiza extend_border_grab_area e dim_inactive em looknfeel.lua (com backup)
  --with-breeze       Carrega hypr/kde-breeze.lua (cantos arredondados, sombras e animações suaves)
  --floating-default  Define floating como layout padrão dos workspaces
  --enable-plugins    Ativa mateus.{alttab,snappreview,windowmenu,desktopmenu,overview} e reinicia a shell
  --all               Ativa todas as opções visuais e plugins (--with-breeze --enable-plugins --floating-default --with-looknfeel --with-bindings)
  -h, --help          Mostra esta ajuda
EOF
}

for arg in "$@"; do
  case "$arg" in
    --with-bindings) WITH_BINDINGS=1 ;;
    --with-looknfeel) WITH_LOOKNFEEL=1 ;;
    --with-breeze) WITH_BREEZE=1 ;;
    --floating-default) FLOATING_DEFAULT=1 ;;
    --enable-plugins) ENABLE_PLUGINS=1 ;;
    --all)
      WITH_BINDINGS=1
      WITH_LOOKNFEEL=1
      WITH_BREEZE=1
      FLOATING_DEFAULT=1
      ENABLE_PLUGINS=1
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Opção desconhecida: $arg" >&2
      usage >&2
      exit 1
      ;;
  esac
done

backup_file() {
  local f="$1"
  if [[ -f "$f" ]]; then
    cp "$f" "${f}.bak.$(date +%s)"
  fi
}

mkdir -p "$HYPR_DIR" "$BIN_DIR" "$OMARCHY_PLUGINS_DIR"

cp "$PLUGIN_DIR/hypr/kde-floating.lua" "$HYPR_DIR/kde-floating.lua"
cp "$PLUGIN_DIR/hypr/kde-titlebar.lua" "$HYPR_DIR/kde-titlebar.lua"
cp "$PLUGIN_DIR/hypr/kde-breeze.lua" "$HYPR_DIR/kde-breeze.lua"
cp "$PLUGIN_DIR/hypr/window-state.lua" "$HYPR_DIR/window-state.lua"

for script in kde-maximize kde-pin kde-quicktile kde-edgesnap kde-unminimize kde-show-desktop; do
  install -m 0755 "$PLUGIN_DIR/scripts/$script" "$BIN_DIR/$script"
done

for companion in mateus.alttab mateus.snappreview mateus.windowmenu mateus.desktopmenu mateus.overview; do
  if [[ -d "$PLUGIN_DIR/plugins/$companion" ]]; then
    rm -rf "$OMARCHY_PLUGINS_DIR/$companion"
    cp -r "$PLUGIN_DIR/plugins/$companion" "$OMARCHY_PLUGINS_DIR/$companion"
  fi
done

if [[ -f "$HYPRLAND_LUA" ]]; then
  backup_file "$HYPRLAND_LUA"
  python3 - "$HYPRLAND_LUA" <<'PY'
import pathlib, re, sys

path = pathlib.Path(sys.argv[1])
text = path.read_text()

ws_pat = re.compile(r'^[ \t]*require\("hypr\.window-state"\)[ \t]*$', re.MULTILINE)
kf_pat = re.compile(r'^[ \t]*require\("hypr\.kde-floating"\)[ \t]*$', re.MULTILINE)
ln_pat = re.compile(r'^[ \t]*require\("hypr\.looknfeel"\)[ \t]*$', re.MULTILINE)

ws_line = '-- Remember floating window size/position (from omarchy-kde-dock)\nrequire("hypr.window-state")\n'
kf_line = '-- Optional KDE-style floating preset (from omarchy-kde-dock)\nrequire("hypr.kde-floating")\n'

ws_m = ws_pat.search(text)
kf_m = kf_pat.search(text)

if ws_m and kf_m and ws_m.start() > kf_m.start():
    # Move window-state before kde-floating so destroy reads pre-snap geometry first.
    text = ws_pat.sub("", text, count=1)
    kf_m = kf_pat.search(text)
    pos = kf_m.start()
    text = text[:pos] + ws_line + "\n" + text[pos:]
    print("Reordenado: require(\"hypr.window-state\") movido para antes de require(\"hypr.kde-floating\").")
elif not ws_m:
    target = kf_m or ln_pat.search(text)
    if target:
        pos = target.start()
        text = text[:pos] + ws_line + "\n" + text[pos:]
    else:
        if not text.endswith("\n"):
            text += "\n"
        text += "\n" + ws_line

if not kf_pat.search(text):
    if not text.endswith("\n"):
        text += "\n"
    text += "\n" + kf_line

tb_pat = re.compile(r'^[ \t]*require\("hypr\.kde-titlebar"\)[ \t]*$', re.MULTILINE)
tg_pat = re.compile(r'^[ \t]*require\("default\.hypr\.toggles"\)[ \t]*$', re.MULTILINE)
tb_line = 'require("hypr.kde-titlebar")\n'
if not tb_pat.search(text):
    tg_m = tg_pat.search(text)
    if tg_m:
        end = tg_m.end()
        text = text[:end] + "\n" + tb_line.rstrip("\n") + text[end:]
    else:
        if not text.endswith("\n"):
            text += "\n"
        text += "\n" + tb_line

# Collapse accidental triple+ blank lines from reordering.
text = re.sub(r'\n{3,}', '\n\n', text)
path.write_text(text)
PY
else
  echo "Aviso: $HYPRLAND_LUA não encontrado; adicione require(\"hypr.window-state\") antes de require(\"hypr.kde-floating\") manualmente." >&2
fi

if (( WITH_BINDINGS )); then
  touch "$BINDINGS_LUA"
  backup_file "$BINDINGS_LUA"
  python3 - "$BINDINGS_LUA" <<'PY'
import pathlib, re, sys

path = pathlib.Path(sys.argv[1])
text = path.read_text()

BEGIN = "-- BEGIN omarchy-kde-dock bindings"
END = "-- END omarchy-kde-dock bindings"

BLOCK = f"""{BEGIN}
-- Layout-aware SUPER + arrows: Quick Tile on floating windows, directional focus on tiled (dwindle/scrolling).
local function smart_arrow(dir, tile_action)
  return function()
    local win = hl.get_active_window()
    if win and win.floating then
      hl.exec_cmd((os.getenv("HOME") or "") .. "/.local/bin/kde-quicktile " .. tile_action)
    else
      hl.dispatch(hl.dsp.focus({{ direction = dir }}))
    end
  end
end

o.rebind("SUPER + LEFT", "Quick Tile left / Focus left", smart_arrow("l", "left"))
o.rebind("SUPER + RIGHT", "Quick Tile right / Focus right", smart_arrow("r", "right"))
o.rebind("SUPER + UP", "Quick Tile up / Focus up", smart_arrow("u", "up"))
o.rebind("SUPER + DOWN", "Quick Tile down / Focus down", smart_arrow("d", "down"))

-- Restore most recently minimized window from special:minimized to current workspace.
o.bind("SUPER + ALT + M", "Restore last minimized window", (os.getenv("HOME") or "") .. "/.local/bin/kde-unminimize")

-- KDE-style visual Alt+Tab task switcher with switch on Alt_L release.
-- Leaves Alt_R alone so Superwhisper push-to-talk (ALT + Alt_R) keeps working.
local alttab_open = false
hl.unbind("ALT + TAB")
hl.unbind("ALT + SHIFT + TAB")
o.bind("ALT + TAB", "Alt+Tab window switcher (next)", function()
  alttab_open = true
  hl.exec_cmd("omarchy-shell mateus.alttab next")
end)
o.bind("ALT + SHIFT + TAB", "Alt+Tab window switcher (previous)", function()
  alttab_open = true
  hl.exec_cmd("omarchy-shell mateus.alttab prev")
end)
o.bind("Alt_L", "Alt+Tab switch on release", function()
  if alttab_open then
    alttab_open = false
    hl.exec_cmd("omarchy-shell mateus.alttab confirm")
  end
end, {{ release = true, transparent = true, ignore_mods = true, non_consuming = true }})

-- KDE-style drag-to-edge snap + live translucent preview (SUPER + Left Mouse).
local super_dragging = false
hl.bind("SUPER + mouse:272", function()
  super_dragging = true
  hl.exec_cmd("omarchy-shell mateus.snappreview start")
end, {{ transparent = true, non_consuming = true }})
hl.bind("mouse:272", function()
  if super_dragging then
    super_dragging = false
    hl.exec_cmd("omarchy-shell mateus.snappreview stop; " .. (os.getenv("HOME") or "") .. "/.local/bin/kde-edgesnap")
  end
end, {{ release = true, transparent = true, ignore_mods = true, non_consuming = true }})
{END}"""

pattern = re.compile(re.escape(BEGIN) + r".*?" + re.escape(END), re.DOTALL)
if pattern.search(text):
    text = pattern.sub(BLOCK, text, count=1)
    path.write_text(text)
    print(f"Bloco de atalhos atualizado em {path}")
else:
    conflicts = [k for k in ("kde-quicktile", "kde-unminimize", "mateus.alttab", "mateus.snappreview") if k in text]
    if conflicts:
        print(
            f"Aviso: {path} já possui atalhos manuais ({', '.join(conflicts)}). "
            "Nada foi alterado para evitar duplicação.",
            file=sys.stderr,
        )
    else:
        if text and not text.endswith("\n"):
            text += "\n"
        if text:
            text += "\n"
        text += BLOCK + "\n"
        path.write_text(text)
        print(f"Bloco de atalhos adicionado em {path}")
PY
fi

if (( WITH_LOOKNFEEL )); then
  touch "$LOOKNFEEL_LUA"
  backup_file "$LOOKNFEEL_LUA"
  python3 - "$LOOKNFEEL_LUA" <<'PY'
import pathlib, re, sys

path = pathlib.Path(sys.argv[1])
text = path.read_text()

BEGIN = "-- BEGIN omarchy-kde-dock looknfeel"
END = "-- END omarchy-kde-dock looknfeel"

BLOCK = f"""{BEGIN}
hl.config({{
  general = {{ extend_border_grab_area = 12 }},
  decoration = {{ dim_inactive = true, dim_strength = 0.12 }},
}})
{END}"""

pattern = re.compile(re.escape(BEGIN) + r".*?" + re.escape(END), re.DOTALL)
if pattern.search(text):
    text = pattern.sub(BLOCK, text, count=1)
    path.write_text(text)
    print(f"Bloco looknfeel atualizado em {path}")
elif "dim_inactive" in text or "extend_border_grab_area" in text:
    print(
        f"Aviso: {path} já configura dim_inactive ou extend_border_grab_area. "
        "Nada foi alterado para evitar sobrescrever sua config.",
        file=sys.stderr,
    )
else:
    if text and not text.endswith("\n"):
        text += "\n"
    if text:
        text += "\n"
    text += BLOCK + "\n"
    path.write_text(text)
    print(f"Bloco looknfeel adicionado em {path}")
PY
fi

if (( WITH_BREEZE )) && [[ -f "$HYPRLAND_LUA" ]]; then
  python3 - "$HYPRLAND_LUA" <<'PY'
import pathlib, re, sys

path = pathlib.Path(sys.argv[1])
text = path.read_text()
br_pat = re.compile(r'^[ \t]*require\("hypr\.kde-breeze"\)[ \t]*$', re.MULTILINE)
tb_pat = re.compile(r'^[ \t]*require\("hypr\.kde-titlebar"\)[ \t]*$', re.MULTILINE)
tg_pat = re.compile(r'^[ \t]*require\("default\.hypr\.toggles"\)[ \t]*$', re.MULTILINE)
if not br_pat.search(text):
    anchor = tb_pat.search(text) or tg_pat.search(text)
    if anchor:
        end = anchor.end()
        text = text[:end] + '\nrequire("hypr.kde-breeze")' + text[end:]
    else:
        if not text.endswith("\n"):
            text += "\n"
        text += '\nrequire("hypr.kde-breeze")\n'
    text = re.sub(r'\n{3,}', '\n\n', text)
    path.write_text(text)
    print("Adicionado require(\"hypr.kde-breeze\") ao hyprland.lua.")
PY
fi

if (( FLOATING_DEFAULT )) && command -v omarchy >/dev/null 2>&1; then
  omarchy hyprland workspace layout default floating
fi

if (( ENABLE_PLUGINS )) && command -v omarchy >/dev/null 2>&1; then
  for p in mateus.alttab mateus.snappreview mateus.windowmenu mateus.desktopmenu mateus.overview; do
    omarchy plugin enable "$p"
  done
fi

if command -v hyprctl >/dev/null 2>&1; then
  hyprctl reload
  ERRORS="$(hyprctl configerrors || true)"
  if [[ -n "$ERRORS" ]]; then
    echo "Aviso: hyprctl configerrors reportou:" >&2
    echo "$ERRORS" >&2
  fi
fi

if (( ENABLE_PLUGINS )) && command -v omarchy >/dev/null 2>&1; then
  omarchy restart shell
fi

echo "Preset KDE instalado em $HYPR_DIR/{window-state,kde-floating,kde-titlebar,kde-breeze}.lua"
echo "Scripts instalados em $BIN_DIR/kde-{maximize,pin,quicktile,edgesnap,unminimize,show-desktop}"
echo "Plugins copiados para $OMARCHY_PLUGINS_DIR/mateus.{alttab,snappreview,windowmenu,desktopmenu,overview}"
if (( ! ENABLE_PLUGINS )); then
  echo "Para ativar os plugins: omarchy plugin enable mateus.alttab mateus.snappreview mateus.windowmenu mateus.desktopmenu mateus.overview && omarchy restart shell"
fi
if (( ! WITH_BINDINGS )); then
  echo "Dica: use --with-bindings (ou --all) para adicionar os atalhos automaticamente em bindings.lua."
fi
