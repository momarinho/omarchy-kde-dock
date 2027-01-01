import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// Translucent KDE-style snap preview overlay shown only while dragging a
// floating window with SUPER + Left Mouse toward a monitor edge or corner.
// Zero timers or processes run when idle.
Item {
  id: root

  property var shell: null
  property var manifest: null

  property bool dragging: false
  property bool canSnap: false
  property bool windowMoved: false
  property real startWinX: 0
  property real startWinY: 0
  property var monitors: []
  property string activeMonitorName: ""
  property string activeZone: ""
  property real boxX: 0
  property real boxY: 0
  property real boxW: 0
  property real boxH: 0

  readonly property int edgeThreshold: 20
  readonly property int cornerThreshold: 150
  readonly property int insetGap: Style.space(4)

  function startDrag() {
    dragging = true
    canSnap = false
    windowMoved = false
    activeZone = ""
    activeMonitorName = ""
    initProc.buf = ""
    initProc.running = false
    initProc.running = true
  }

  function stopDrag() {
    dragging = false
    canSnap = false
    windowMoved = false
    activeZone = ""
    activeMonitorName = ""
    pollTimer.stop()
  }

  function handleInit(rawJson) {
    if (!dragging) return
    var parsed = null
    try {
      parsed = JSON.parse(rawJson || "{}")
    } catch (e) {
      parsed = null
    }
    if (!parsed || !parsed.canSnap || !Array.isArray(parsed.monitors)) {
      canSnap = false
      pollTimer.stop()
      return
    }
    startWinX = Number(parsed.wx) || 0
    startWinY = Number(parsed.wy) || 0
    monitors = parsed.monitors
    canSnap = true
    pollCursor()
    pollTimer.start()
  }

  function pollCursor() {
    if (!dragging || !canSnap || cursorProc.running) return
    cursorProc.buf = ""
    cursorProc.running = true
  }

  function updateFromCursor(rawOut) {
    if (!dragging || !canSnap) return
    var lines = String(rawOut || "").trim().split("\n")
    var rawPos = lines[0] || ""
    if (lines.length >= 2) {
      var parts = lines[1].trim().split(",")
      if (parts.length >= 2) {
        var wx = parseInt(parts[0], 10)
        var wy = parseInt(parts[1], 10)
        if (!isNaN(wx) && !isNaN(wy) && (Math.abs(wx - startWinX) >= 4 || Math.abs(wy - startWinY) >= 4)) {
          windowMoved = true
        }
      }
    }
    if (!windowMoved) {
      activeZone = ""
      activeMonitorName = ""
      return
    }
    var text = rawPos.trim()
    var comma = text.indexOf(",")
    if (comma < 0) return
    var cx = parseInt(text.slice(0, comma).trim(), 10)
    var cy = parseInt(text.slice(comma + 1).trim(), 10)
    if (isNaN(cx) || isNaN(cy)) return

    var mon = null
    for (var i = 0; i < monitors.length; i++) {
      var m = monitors[i]
      if (cx >= m.x && cx < m.x + m.w && cy >= m.y && cy < m.y + m.h) {
        mon = m
        break
      }
    }
    if (!mon) {
      activeZone = ""
      activeMonitorName = ""
      return
    }

    var lx = cx - mon.x
    var ly = cy - mon.y
    var rTop = mon.rTop || 0
    var rBottom = mon.rBottom || 0
    var rLeft = mon.rLeft || 0
    var rRight = mon.rRight || 0

    var zone = ""
    if (lx <= rLeft + edgeThreshold) {
      if (ly <= rTop + cornerThreshold) zone = "top_left"
      else if (ly >= mon.h - rBottom - cornerThreshold) zone = "bottom_left"
      else zone = "left"
    } else if (lx >= mon.w - rRight - edgeThreshold) {
      if (ly <= rTop + cornerThreshold) zone = "top_right"
      else if (ly >= mon.h - rBottom - cornerThreshold) zone = "bottom_right"
      else zone = "right"
    } else if (ly <= rTop + edgeThreshold) {
      zone = "max"
    }

    if (!zone) {
      activeZone = ""
      activeMonitorName = ""
      return
    }

    var areaX = rLeft
    var areaY = rTop
    var areaW = mon.w - rLeft - rRight
    var areaH = mon.h - rTop - rBottom
    var lw = Math.floor(areaW / 2)
    var rw = areaW - lw
    var th = Math.floor(areaH / 2)
    var bh = areaH - th

    var x = areaX
    var y = areaY
    var w = areaW
    var h = areaH

    if (zone === "left") {
      w = lw
    } else if (zone === "right") {
      x = areaX + lw
      w = rw
    } else if (zone === "top_left") {
      w = lw
      h = th
    } else if (zone === "bottom_left") {
      y = areaY + th
      w = lw
      h = bh
    } else if (zone === "top_right") {
      x = areaX + lw
      w = rw
      h = th
    } else if (zone === "bottom_right") {
      x = areaX + lw
      y = areaY + th
      w = rw
      h = bh
    }

    activeMonitorName = String(mon.name || "")
    boxX = x + insetGap
    boxY = y + insetGap
    boxW = Math.max(40, w - insetGap * 2)
    boxH = Math.max(40, h - insetGap * 2)
    activeZone = zone
  }

  Timer {
    id: pollTimer
    interval: 45
    repeat: true
    running: false
    onTriggered: root.pollCursor()
  }

  Process {
    id: initProc
    property string buf: ""
    command: [
      "bash", "-c",
      "FP=0; CFG=\"${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/shell.json\"; " +
      "if [ -f \"$CFG\" ] && jq -e 'any(.plugins[]?; .id == \"mateus.caelestia\") and (any(.disabledPlugins[]?; . == \"mateus.caelestia\") | not)' \"$CFG\" >/dev/null 2>&1; then FP=4; fi; " +
      "GO=\"$(hyprctl getoption general:gaps_out -j 2>/dev/null | jq -r '.css // \"0 0 0 0\"')\"; " +
      "read -r GT GR GB GL <<< \"$GO\"; GT=${GT:-0}; GR=${GR:-0}; GB=${GB:-0}; GL=${GL:-0}; " +
      "case $GT in *[!0-9]*) GT=0;; esac; case $GR in *[!0-9]*) GR=0;; esac; case $GB in *[!0-9]*) GB=0;; esac; case $GL in *[!0-9]*) GL=0;; esac; " +
      "[ \"$GT\" -lt \"$FP\" ] && GT=$FP; [ \"$GR\" -lt \"$FP\" ] && GR=$FP; [ \"$GB\" -lt \"$FP\" ] && GB=$FP; " +
      "jq -cn --argjson gl \"$GL\" --argjson gt \"$GT\" --argjson gr \"$GR\" --argjson gb \"$GB\" --argjson w \"$(hyprctl activewindow -j 2>/dev/null || echo '{}')\" --argjson ms \"$(hyprctl monitors -j 2>/dev/null || echo '[]')\" '{" +
        "canSnap: (($w.floating // false) == true and (($w.fullscreen // 0) < 2) and (($w.workspace.id // -1) >= 1))," +
        "wx: ($w.at[0] // 0), wy: ($w.at[1] // 0)," +
        "monitors: [$ms[] | (.scale // 1) as $s | (if $s > 0 then $s else 1 end) as $sc | " +
        "((.width / $sc) | floor) as $lw | ((.height / $sc) | floor) as $lh | " +
        "(if ((.transform // 0) % 2 == 1) then $lh else $lw end) as $w | " +
        "(if ((.transform // 0) % 2 == 1) then $lw else $lh end) as $h | " +
        "(.reserved // [0,0,0,0]) as $r | " +
        "{name: .name, x: (.x // 0), y: (.y // 0), w: $w, h: $h, rLeft: (($r[0] // 0) + $gl), rTop: (($r[1] // 0) + $gt), rRight: (($r[2] // 0) + $gr), rBottom: (($r[3] // 0) + $gb)}]" +
      "}'"
    ]
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) { initProc.buf += chunk }
    }
    onExited: function(code) {
      var out = initProc.buf
      initProc.buf = ""
      root.handleInit(code === 0 ? out : "{}")
    }
  }

  Process {
    id: cursorProc
    property string buf: ""
    command: ["bash", "-c", "hyprctl cursorpos; hyprctl activewindow -j 2>/dev/null | jq -r 'if .at then \"\\(.at[0]),\\(.at[1])\" else \"\" end'"]
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) { cursorProc.buf += chunk }
    }
    onExited: function(code) {
      var out = cursorProc.buf
      cursorProc.buf = ""
      if (code === 0) root.updateFromCursor(out)
    }
  }

  ShellIpc {
    target: "mateus.snappreview"

    function start(): void { root.startDrag() }
    function stop(): void { root.stopDrag() }
  }

  Variants {
    model: Quickshell.screens

    delegate: Component {
      PanelWindow {
        id: overlay
        required property var modelData

        readonly property bool showing: root.dragging && root.activeZone !== "" && root.activeMonitorName === String(modelData.name)

        screen: modelData
        visible: showing || previewRect.opacity > 0.01
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "mateus-snappreview"

        Rectangle {
          id: previewRect
          x: root.boxX
          y: root.boxY
          width: root.boxW
          height: root.boxH
          radius: Style.cornerRadius
          color: Util.alpha(Commons.Color.accent, 0.18)
          border.width: Math.max(2, Style.space(2))
          border.color: Util.alpha(Commons.Color.accent, 0.85)
          opacity: overlay.showing ? 1 : 0

          Behavior on opacity {
            NumberAnimation {
              duration: Style.duration(overlay.showing ? 120 : 90)
              easing.type: Easing.OutCubic
            }
          }
          Behavior on x {
            enabled: previewRect.opacity > 0.05
            NumberAnimation { duration: Style.duration(120); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
          }
          Behavior on y {
            enabled: previewRect.opacity > 0.05
            NumberAnimation { duration: Style.duration(120); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
          }
          Behavior on width {
            enabled: previewRect.opacity > 0.05
            NumberAnimation { duration: Style.duration(120); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
          }
          Behavior on height {
            enabled: previewRect.opacity > 0.05
            NumberAnimation { duration: Style.duration(120); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
          }
        }
      }
    }
  }
}
