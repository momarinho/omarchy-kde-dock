# Omarchy KDE-Style Dock (`mateus.dock`)

Plugin de dock personalizado para o [Omarchy](https://omarchy.org/) (clone do `omarchy.dock`, mantendo o ID `mateus.dock` no `manifest.json` para compatibilidade com o `shell.json`) + preset **opcional** do Hyprland para deixar janelas *floating* mais próximas do KDE Plasma.

> **Nota sobre o nome / PRs upstream:** o nome do repositório pode mudar, mas a pasta local de instalação deve continuar sendo `~/.config/omarchy/plugins/mateus.dock` (igual ao `id` no `manifest.json`). Quando as mudanças são levadas para PR no `omacom/omarchy`, elas seguem os nomes oficiais do próprio Omarchy (`omarchy.dock`).

> [!NOTE]
> **Atualização visual (dez/2026) — estilo mais arredondado / Material 3 + Show Desktop integrado:**
> A `DockShelf` e o `AppGrid` foram refinados para alinhar com visuais estilo Caelestia/Material 3:
> - **Shelf da dock (`DockShelf.qml`):** cantos mais arredondados (`0.36 × slotSize`), fundo tonal usando `Commons.Color.bar.background` (`0.88` de opacidade) e borda sutil de `1px`.
> - **Botão "Mostrar área de trabalho" integrado (`DockShelf.qml`):** no modo **sem estender** (`!extend`), a pílula solta foi substituída por uma extremidade embutida diretamente na cápsula da dock, seguindo a curvatura e a borda contínua, com divisor sutil e grip centralizado.
> - **Grade de apps (`AppGrid.qml`):** card principal com `radius: 22px`, campo de busca em formato de pílula, seleção de ícone mais arredondada (`14px`) e borda sutil.
> - **Correção no Overview (`plugins/mateus.overview/OverviewWindowCard.qml`):** adicionado null-guard em `strings.t(...)` para eliminar warnings `TypeError: Cannot call method 't' of null` no `journalctl`.
>
> **Nenhuma opção do `shell.json`, atalho ou comando IPC foi alterado** — o botão continua podendo ser desligado no menu da dock (`showDesktopButton`) e todas as cores seguem o tema ativo do Omarchy automaticamente. Se preferir o visual anterior (mais translúcido / pílula separada), basta reverter com `git checkout a831588 -- DockShelf.qml AppGrid.qml`.

> [!TIP]
> **Modo Caelestia opcional (`"caelestia": true` em `.dock` no `shell.json`):**
> Por padrão vem **desligado** (`false`), mantendo a pílula KDE acima intacta para todos os usuários. Ao ativar:
> ```json
> "dock": {
>   "caelestia": true
> }
> ```
> - **Fundos disponíveis (`auto` / `glassy` / `opaque` / `none`):**
>   - `auto`: respeita o desktop vazio (ícones soltos sem fundo) e mostra a dock fundida apenas quando há janelas no workspace (acompanhando o acabamento opaco ou fosco do painel no modo `caelestia: true`).
>   - `glassy` (**Vidro fosco**): fundo translúcido (`0.35`) com blur real do Hyprland (igual ao painel em `glassy`), tanto na dock flutuante SDF quanto estendida.
>   - `opaque` (**Opaco**): fundo sólido (`1.0`) sempre visível.
>   - `none` (**Limpo**): sempre transparente.
> - **Sem estender (`extend: false`):** a dock derrete na borda/moldura de 4px usando o shader GPU SDF pré-compilado (`shaders/caelestia_blob.{vert,frag}.qsb`, não precisa instalar `qt6-shadertools`), com arcos circulares `smin` sem contorno/emenda, deformação *jelly* e física elástica M3 no `tuckMotion`. O hover do botão **Mostrar área de trabalho** reutiliza o mesmo shader recortado no divisor para seguir exatamente a curva arredondada + o arco côncavo.
> - **Estendida às bordas (`extend: true`):** faixa contínua na cor/acabamento escolhido (opaco ou fosco com blur), cápsula tonal abraçando os ícones e divisor suave do Show Desktop.
> - **Grade de apps fundida (`AppGrid.qml`):** no modo `"caelestia": true`, a grade de apps desliza da borda inferior fundida via shader GPU SDF (acompanhando o acabamento fosco com blur quando painel/dock estão em `glassy`), busca em pílula com contador de resultados e alinhamento automático pela posição da barra (mantendo o card centralizado padrão para quem usa `caelestia: false`).
> - **Indicador de app aberto:** recuado levemente para ficar centralizado dentro da dock/cápsula.

## O que vem incluído

### Dock (`mateus.dock`)
- **Espaço reservado no modo `always` (`exclusiveZone`)** — inclusive quando uma janela está **maximizada** (`fullscreenMode === 1`), igual ao KDE; tela cheia real (`F11` / `fullscreenMode >= 2`) continua cobrindo a dock.
- **Extend to edges** (`extend`), **Alinhamento** (`start` / `center` / `end`) e **Tamanho dos ícones** (`small` / `medium` / `large`).
- **Visibilidade:** `always`, `first-app`, `dodge` (incluindo janelas em *special workspace* visível), `dodge-active` (desvia apenas da janela focada) e `hidden`.
- **Indicador de múltiplas janelas:** até 4 pontos centralizados entre o ícone e a borda da `shelf` (pílula + cor accent quando focado).
- **Separador** sutil entre apps fixados e apps abertos.
- **Scroll no ícone** para alternar entre janelas abertas do app.
- **Lista de janelas por título** no menu de botão direito (largura automática via `contentWidth`).
- **Menu de ações da janela estilo KDE** (clique direito no ícone da dock ou no card de preview): **Manter acima das outras** (`pin`), **Maximizar** (`kde-maximize`), **Tela cheia**, **Minimizar**, **Flutuante**, **Centralizar janela**, **Quick Tile ›**, **Opacidade ›**, **Mover para área de trabalho ›** (consciente dos blocos de 10 workspaces por monitor do Omarchy) e **Mover para monitor ›**.
- **Botão Mostrar área de trabalho (Peek at Desktop)** na extremidade da dock (tira sutil na dock estendida ou ponta integrada na própria cápsula no modo flutuante, alternável no menu da dock).
- **Duplo clique** na faixa vazia da barra estendida para alternar o fundo (`auto` → `glassy` → `none`).
- **Preview de janelas estilo KDE** (`WindowPreview.qml` via `ScreencopyView` com `live: false`, botão `▲` para fixar acima, botão `×` / clique do meio para fechar, clique direito para menu de ações, fallback para minimizadas e toggle no menu).
- **Menu Layout sempre atualizado** por monitor e traduções (`en`, `pt-BR`, `pt`) seguindo `Commons.I18n.language`.

### Preset opcional para Hyprland (`hypr/` + `scripts/` + `plugins/`)
- `cursor.no_warps = true` e `cursor.warp_on_change_workspace = 0` (cursor não é jogado ao focar janelas ou trocar de workspace)
- `general.snap` ativado (janelas flutuantes grudam nas bordas da tela e de outras janelas)
- `scripts/kde-maximize` + `hypr/kde-floating.lua`: intercepta maximizar nativo (`fullscreen == 1`) em janelas *floating* e converte em redimensionamento pela área útil (`monitor.reserved` + `hyprbars`) com `fullscreen = 0`.
- `scripts/kde-pin`: fixa/desafixa a janela acima das outras sem redimensionar nem centralizar (usado pelo menu `⋮`, dock, prévia de janelas e Overview).
- `scripts/kde-show-desktop`: alterna minimizar todas as janelas visíveis do workspace atual para `special:minimized` e restaurá-las preservando o foco.
- `hypr/kde-breeze.lua`: polimento visual estilo Breeze opcional (`rounding = 8`, sombras macias, `dim_inactive = 0.08`, bordas de redimensionamento confortáveis e animações suaves).
- `plugins/mateus.windowmenu`: menu completo de operações da janela ancorado na barra de título (acionado pelo botão `⋮`, clique direito no Overview ou IPC `omarchy-shell mateus.windowmenu toggle|openFor`).
- `plugins/mateus.desktopmenu`: menu de clique direito no wallpaper vazio (`WlrLayer.Bottom` → popup em `WlrLayer.Overlay`, com submenu *Workspace Layout* alinhado pela altura real dos itens e separadores); clique do meio abre a Visão Geral; duplo clique esquerdo preserva o seletor de papel de parede.
- `plugins/mateus.overview`: Visão Geral / Present Windows com miniaturas reais (`ScreencopyView`), busca instantânea, alternância *Área atual* / *Todas*, pílulas de workspace/minimizadas, botões `▲`/`×`, clique direito para menu da janela e **Hot Corner no canto superior esquerdo** (ativado por padrão, alternável no topo do Overview).
- `scripts/kde-quicktile`: Quick Tile por teclado (`left|right|up|down`) e direto (`snap-max|snap-left|snap-right|snap-top_left|snap-bottom_left|snap-top_right|snap-bottom_right`), respeitando escala mista, `reserved`, `border_size`, `hyprbars` e clamp de tamanho mínimo (`applied_x/y/w/h`). No bloco de atalhos (`--with-bindings`), `SUPER + setas` é sensível ao layout: faz Quick Tile em janelas *floating* e foco direcional em *tiled* (`dwindle`/`scrolling`).
- `scripts/kde-edgesnap`: snap de arraste com `SUPER + LMB` detectando bordas (`EDGE=20px`) e cantos (`CORNER=150px`). *(Limitação do Hyprland 0.57.2: não há evento Lua de início/fim do drag nativo pela barra `hyprbars`.)*
- `scripts/kde-unminimize`: restaura a janela mais recentemente focada de `special:minimized` para o workspace ativo.
- `hypr/window-state.lua`: persistência KDE-style (tamanho/posição por `class` em `~/.local/state/hypr-window-state/windows.tsv`, restaurando geometria pré-snap e aplicando cascata `+28px`). **Deve carregar antes de `require("hypr.kde-floating")` (ou `require("hypr.looknfeel")`) no `hyprland.lua`** — o instalador já garante essa ordem.
- `plugins/mateus.alttab`: switcher visual MRU nativo Quickshell (`ScreencopyView`, fallback com ícone, badges de workspace/minimizada/dropdown, tema Omarchy ao vivo, IPC `next|prev|confirm|cancel`).
- `plugins/mateus.snappreview`: contorno translúcido click-through (`WlrLayer.Top`, zero CPU parado) sincronizado com `kde-edgesnap`.

> **Nota sobre `Alt_R`:** o auto-confirm do `Alt+Tab` usa apenas `Alt_L` com `release = true` para não interferir no `ALT + Alt_R` (push-to-talk do Superwhisper).

---

## Instalação

Clone o repositório **sempre** para a pasta `~/.config/omarchy/plugins/mateus.dock` (para corresponder ao `id` no `manifest.json`):

```bash
git clone https://github.com/momarinho/omarchy-kde-dock.git ~/.config/omarchy/plugins/mateus.dock
omarchy restart shell
```

### Instalar o preset opcional do Hyprland

**Automático (recomendado para instalar tudo de uma vez):**
```bash
~/.config/omarchy/plugins/mateus.dock/scripts/install-kde-floating.sh --all
```

O instalador aceita flags individuais (todas idempotentes e criando backup `.bak.*` antes de editar):

| Flag | O que faz |
|---|---|
| *(sem flags)* | Copia `window-state.lua`, `kde-floating.lua`, `kde-titlebar.lua`, `kde-breeze.lua`, scripts em `~/.local/bin/`, plugins `mateus.{alttab,snappreview,windowmenu,desktopmenu,overview}` e ordena os `require()` no `hyprland.lua` |
| `--with-bindings` | Adiciona/atualiza o bloco de atalhos marcado (`-- BEGIN/END omarchy-kde-dock bindings`) em `~/.config/hypr/bindings.lua` *(pula com aviso se já houver atalhos manuais para evitar duplicação)* |
| `--with-looknfeel` | Adiciona/atualiza `extend_border_grab_area = 12` e `dim_inactive = true` (`dim_strength = 0.12`) em `~/.config/hypr/looknfeel.lua` |
| `--with-breeze` | Carrega `hypr/kde-breeze.lua` no `hyprland.lua` (cantos arredondados, sombras macias e animações suaves estilo Breeze) |
| `--floating-default` | Executa `omarchy hyprland workspace layout default floating` |
| `--enable-plugins` | Habilita `mateus.{alttab,snappreview,windowmenu,desktopmenu,overview}` e executa `omarchy restart shell` |
| `--all` | Ativa todas as opções acima |

---

## Atualização em outro PC

Se o outro PC já tinha apenas a dock (ou uma versão antiga do preset), basta rodar:

```bash
# Só se o remote ainda estiver com o nome antigo:
# git -C ~/.config/omarchy/plugins/mateus.dock remote set-url origin https://github.com/momarinho/omarchy-kde-dock.git

git -C ~/.config/omarchy/plugins/mateus.dock pull
~/.config/omarchy/plugins/mateus.dock/scripts/install-kde-floating.sh --all
```

Depois valide:
```bash
hyprctl reload && hyprctl configerrors
```
Se `configerrors` vier vazio, está tudo pronto.

> **Se o `bindings.lua` já tiver os atalhos antigos manualmente:** o `--with-bindings` não vai sobrescrever nem duplicar; basta confirmar ou substituir manualmente pelo trecho abaixo.

---

### Atalhos manuais (`~/.config/hypr/bindings.lua`)

Caso prefira não usar `--with-bindings`:

```lua
-- BEGIN omarchy-kde-dock bindings
-- Setas adaptáveis ao layout: Quick Tile em janelas floating, foco direcional em tiled (dwindle/scrolling).
local function smart_arrow(dir, tile_action)
  return function()
    local win = hl.get_active_window()
    if win and win.floating then
      hl.exec_cmd((os.getenv("HOME") or "") .. "/.local/bin/kde-quicktile " .. tile_action)
    else
      hl.dispatch(hl.dsp.focus({ direction = dir }))
    end
  end
end

o.rebind("SUPER + LEFT", "Quick Tile left / Focus left", smart_arrow("l", "left"))
o.rebind("SUPER + RIGHT", "Quick Tile right / Focus right", smart_arrow("r", "right"))
o.rebind("SUPER + UP", "Quick Tile up / Focus up", smart_arrow("u", "up"))
o.rebind("SUPER + DOWN", "Quick Tile down / Focus down", smart_arrow("d", "down"))

-- Restaurar última janela minimizada de special:minimized para o workspace ativo.
o.bind("SUPER + ALT + M", "Restore last minimized window", (os.getenv("HOME") or "") .. "/.local/bin/kde-unminimize")

-- Alt+Tab visual com troca ao soltar Alt_L (Alt_R fica livre pro Superwhisper).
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
end, { release = true, transparent = true, ignore_mods = true, non_consuming = true })

-- Preview translúcido + edge snap ao arrastar com SUPER + botão esquerdo.
local super_dragging = false
hl.bind("SUPER + mouse:272", function()
  super_dragging = true
  hl.exec_cmd("omarchy-shell mateus.snappreview start")
end, { transparent = true, non_consuming = true })
hl.bind("mouse:272", function()
  if super_dragging then
    super_dragging = false
    hl.exec_cmd("omarchy-shell mateus.snappreview stop; " .. (os.getenv("HOME") or "") .. "/.local/bin/kde-edgesnap")
  end
end, { release = true, transparent = true, ignore_mods = true, non_consuming = true })
-- END omarchy-kde-dock bindings
```

### Look'n'feel opcional (`~/.config/hypr/looknfeel.lua`)

```lua
-- BEGIN omarchy-kde-dock looknfeel
hl.config({
  general = { extend_border_grab_area = 12 },
  decoration = { dim_inactive = true, dim_strength = 0.12 },
})
-- END omarchy-kde-dock looknfeel
```

### Ordem no `~/.config/hypr/hyprland.lua`

Se editar manualmente, mantenha `window-state` **antes** de `kde-floating` (ou `looknfeel`) para ler a geometria pré-snap antes da limpeza em `window.destroy`:

```lua
require("hypr.window-state")
require("hypr.kde-floating")
```

---

## Scripts de teste

- **Auto-teste visual com vídeo + frames PNG** (restaura a configuração original da dock ao sair):
  ```bash
  ~/.config/omarchy/plugins/mateus.dock/scripts/auto-test-dock.sh
  ```
- **Roteiro interativo gravado:**
  ```bash
  ~/.config/omarchy/plugins/mateus.dock/scripts/verify-dock.sh
  ```
