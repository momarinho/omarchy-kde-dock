# Omarchy KDE-Style Dock (`mateus.dock`)

Plugin de dock personalizado para o [Omarchy](https://omarchy.org/) (clone do `omarchy.dock`, mantendo o ID `mateus.dock` no `manifest.json` para compatibilidade com o `shell.json`) + preset **opcional** do Hyprland para deixar janelas *floating* mais próximas do KDE Plasma.

> **Nota sobre o nome / PRs upstream:** o nome do repositório pode mudar, mas a pasta local de instalação deve continuar sendo `~/.config/omarchy/plugins/mateus.dock` (igual ao `id` no `manifest.json`). Quando as mudanças são levadas para PR no `omacom/omarchy`, elas seguem os nomes oficiais do próprio Omarchy (`omarchy.dock`).

## O que vem incluído

### Dock (`mateus.dock`)
- **Espaço reservado no modo `always` (`exclusiveZone`)** — inclusive quando uma janela está **maximizada** (`fullscreenMode === 1`), igual ao KDE; tela cheia real (`F11` / `fullscreenMode >= 2`) continua cobrindo a dock.
- **Extend to edges** (`extend`), **Alinhamento** (`start` / `center` / `end`) e **Tamanho dos ícones** (`small` / `medium` / `large`).
- **Visibilidade:** `always`, `first-app`, `dodge` (incluindo janelas em *special workspace* visível), `dodge-active` (desvia apenas da janela focada) e `hidden`.
- **Indicador de múltiplas janelas:** até 4 pontos centralizados entre o ícone e a borda da `shelf` (pílula + cor accent quando focado).
- **Separador** sutil entre apps fixados e apps abertos.
- **Scroll no ícone** para alternar entre janelas abertas do app.
- **Lista de janelas por título** no menu de botão direito (largura automática via `contentWidth`).
- **Duplo clique** na faixa vazia da barra estendida para alternar o fundo (`auto` → `glassy` → `none`).
- **Preview de janelas estilo KDE** (`WindowPreview.qml` via `ScreencopyView` com `live: false`, botão `×` / clique do meio para fechar, fallback para minimizadas e toggle no menu).
- **Menu Layout sempre atualizado** por monitor e traduções (`en`, `pt-BR`, `pt`) seguindo `Commons.I18n.language`.

### Preset opcional para Hyprland (`hypr/` + `scripts/` + `plugins/`)
- `cursor.no_warps = true` e `cursor.warp_on_change_workspace = 0` (cursor não é jogado ao focar janelas ou trocar de workspace)
- `general.snap` ativado (janelas flutuantes grudam nas bordas da tela e de outras janelas)
- `scripts/kde-maximize` + `hypr/kde-floating.lua`: intercepta maximizar nativo (`fullscreen == 1`) em janelas *floating* e converte em redimensionamento pela área útil (`monitor.reserved` + `hyprbars`) com `fullscreen = 0`.
- `scripts/kde-quicktile`: Quick Tile por teclado (`left|right|up|down`) e direto (`snap-max|snap-left|snap-right|snap-top_left|snap-bottom_left|snap-top_right|snap-bottom_right`), respeitando escala mista, `reserved`, `border_size`, `hyprbars` e clamp de tamanho mínimo (`applied_x/y/w/h`).
- `scripts/kde-edgesnap`: snap de arraste com `SUPER + LMB` detectando bordas (`EDGE=20px`) e cantos (`CORNER=150px`). *(Limitação do Hyprland 0.57.2: não há evento Lua de início/fim do drag nativo pela barra `hyprbars`.)*
- `scripts/kde-unminimize`: restaura a janela mais recentemente focada de `special:minimized` para o workspace ativo.
- `hypr/window-state.lua`: persistência KDE-style (tamanho/posição por `class` em `~/.local/state/hypr-window-state/windows.tsv`, restaurando geometria pré-snap e aplicando cascata `+28px`). **Carregue `require("hypr.window-state")` antes de `require("hypr.kde-floating")`** no `hyprland.lua`.
- `plugins/mateus.alttab`: switcher visual MRU nativo Quickshell (`ScreencopyView`, fallback com ícone, badges de workspace/minimizada/dropdown, tema Omarchy ao vivo, IPC `next|prev|confirm|cancel`).
- `plugins/mateus.snappreview`: contorno translúcido click-through (`WlrLayer.Top`, zero CPU parado) sincronizado com `kde-edgesnap`.

> **Nota sobre `Alt_R`:** o auto-confirm do `Alt+Tab` usa apenas `Alt_L` com `release = true` para não interferir no `ALT + Alt_R` (push-to-talk do Superwhisper).

### Atalhos recomendados (`~/.config/hypr/bindings.lua`)

```lua
local alttab_open = false
local super_dragging = false

o.rebind("SUPER + LEFT", "Quick tile left", os.getenv("HOME") .. "/.local/bin/kde-quicktile left")
o.rebind("SUPER + RIGHT", "Quick tile right", os.getenv("HOME") .. "/.local/bin/kde-quicktile right")
o.rebind("SUPER + UP", "Quick tile up", os.getenv("HOME") .. "/.local/bin/kde-quicktile up")
o.rebind("SUPER + DOWN", "Quick tile down", os.getenv("HOME") .. "/.local/bin/kde-quicktile down")
o.bind("SUPER + ALT + M", "Unminimize last window", os.getenv("HOME") .. "/.local/bin/kde-unminimize")
```

*(Adicione também `general.extend_border_grab_area = 12` e `decoration.dim_inactive = true` em `looknfeel.lua`, e lembre-se de rodar `omarchy restart shell` após habilitar plugins novos pela primeira vez.)*

## Instalação

Clone o repositório **sempre** para a pasta `~/.config/omarchy/plugins/mateus.dock` (para corresponder ao `id` no `manifest.json`):

```bash
git clone https://github.com/momarinho/omarchy-kde-dock.git ~/.config/omarchy/plugins/mateus.dock
omarchy-restart-shell
```

### Instalar o preset opcional do Hyprland

```bash
~/.config/omarchy/plugins/mateus.dock/scripts/install-kde-floating.sh
```

*(Ou copie manualmente [`hypr/kde-floating.lua`](hypr/kde-floating.lua) para `~/.config/hypr/kde-floating.lua`, adicione `require("hypr.kde-floating")` ao `~/.config/hypr/hyprland.lua` e rode `hyprctl reload`.)*

## Atualização

```bash
git -C ~/.config/omarchy/plugins/mateus.dock pull
omarchy-restart-shell
```

*(Em instalações antigas que ainda apontam para o nome anterior do repositório, atualize o remote uma vez com:)*
```bash
git -C ~/.config/omarchy/plugins/mateus.dock remote set-url origin https://github.com/momarinho/omarchy-kde-dock.git
```

## Scripts de teste

- **Auto-teste visual com vídeo + frames PNG** (restaura a configuração original da dock ao sair):
  ```bash
  ~/.config/omarchy/plugins/mateus.dock/scripts/auto-test-dock.sh
  ```
- **Roteiro interativo gravado:**
  ```bash
  ~/.config/omarchy/plugins/mateus.dock/scripts/verify-dock.sh
  ```
