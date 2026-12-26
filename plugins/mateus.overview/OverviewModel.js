// Pure helpers for the KDE-style Overview (Present Windows) grid.

function filterWindows(windows, scope, activeWorkspaceId, workspaceFilter, query) {
  var list = windows || []
  var q = String(query || "").trim().toLowerCase()
  var wsFilter = typeof workspaceFilter === "number" ? workspaceFilter : -1

  return list.filter(function(w) {
    if (!w) return false
    if (wsFilter === -2) {
      if (!w.minimized) return false
    } else if (wsFilter >= 1) {
      if (w.workspaceId !== wsFilter || w.minimized || w.special) return false
    } else if (scope === "current") {
      if (w.minimized) return false
      if (w.workspaceId !== activeWorkspaceId && !w.special) return false
    }

    if (q.length > 0) {
      var title = String(w.title || "").toLowerCase()
      var appClass = String(w.appClass || "").toLowerCase()
      if (title.indexOf(q) < 0 && appClass.indexOf(q) < 0) return false
    }
    return true
  })
}

function workspaceTabs(windows) {
  var seen = {}
  var regular = []
  var hasMinimized = false
  var list = windows || []

  for (var i = 0; i < list.length; i++) {
    var w = list[i]
    if (!w) continue
    if (w.minimized) {
      hasMinimized = true
      continue
    }
    if (!w.special && w.workspaceId >= 1 && !seen[w.workspaceId]) {
      seen[w.workspaceId] = true
      regular.push(w.workspaceId)
    }
  }
  regular.sort(function(a, b) { return a - b })
  return { workspaces: regular, hasMinimized: hasMinimized }
}

function computeGrid(count, screenWidth, screenHeight) {
  var n = Math.max(0, Number(count) || 0)
  var sw = Math.max(640, Number(screenWidth) || 1920)
  var sh = Math.max(480, Number(screenHeight) || 1080)
  var spacing = 16
  var usableW = Math.max(320, sw - 120)
  var usableH = Math.max(240, sh - 200)

  if (n === 0) {
    return { columns: 1, cardWidth: 320, thumbHeight: 180, spacing: spacing }
  }

  var cols = n === 1 ? 1 : (n <= 4 ? 2 : (n <= 9 ? 3 : 4))
  if (sw < 1100 && cols > 2) cols = 2
  if (n === 2 && sw >= 900) cols = 2
  if (n === 3 && sw >= 1200) cols = 3

  var rows = Math.ceil(n / cols)
  var maxCardW = Math.floor((usableW - spacing * (cols - 1)) / cols)
  var maxCardH = Math.floor((usableH - spacing * (rows - 1)) / rows)
  var chromeH = 52
  var maxThumbH = Math.max(100, maxCardH - chromeH)

  var cardW = Math.max(210, Math.min(440, maxCardW))
  var thumbH = Math.round(cardW * 0.58)
  if (thumbH > maxThumbH) {
    thumbH = Math.max(100, maxThumbH)
    cardW = Math.max(200, Math.min(cardW, Math.round(thumbH / 0.58)))
  }

  return {
    columns: cols,
    cardWidth: cardW,
    thumbHeight: thumbH,
    spacing: spacing
  }
}

if (typeof module !== "undefined") {
  module.exports = {
    filterWindows: filterWindows,
    workspaceTabs: workspaceTabs,
    computeGrid: computeGrid
  }
}
