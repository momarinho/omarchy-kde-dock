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

### Preset opcional para Hyprland (`hypr/kde-floating.lua` + `scripts/kde-maximize`)
- `cursor.no_warps = true` e `cursor.warp_on_change_workspace = 0` (cursor não é jogado ao focar janelas ou trocar de workspace)
- `general.snap` ativado (janelas flutuantes grudam nas bordas da tela e de outras janelas)
- `scripts/kde-maximize` (instalado em `~/.local/bin/kde-maximize`) + hooks `window.fullscreen` / `window.open` / `window.destroy` em `hypr/kde-floating.lua`: intercepta o maximizar nativo (`fullscreen == 1`) em janelas *floating* (botão `□`, duplo clique e `Super + Alt + F`) e converte automaticamente em redimensionamento pela área útil (`monitor.reserved` + `hyprbars`) com `fullscreen = 0` — sem precisar remapear atalho, respeita barra + dock em qualquer borda/escala, não sofre com `unmaximize_others()`, e novas janelas abertas sobre uma maximizada herdam o maximizado de forma independente.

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
