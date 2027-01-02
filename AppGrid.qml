import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Every app on one grid. Type to narrow it, arrows to move, Enter to launch.
Item {
  id: root

  property var appLibrary: null
  property var dock: null

  property bool opened: false
  property bool panelShown: false
  readonly property bool caelestiaStyle: !!(root.dock && root.dock.caelestiaStyle)
  readonly property bool frostedGrid: caelestiaStyle && !!root.dock && (root.dock.barBackground === "glassy" || root.dock.background === "glassy")
  readonly property string barPosition: root.dock ? root.dock.barPosition : "top"
  readonly property int leftReserve: caelestiaStyle && barPosition === "left" ? Style.bar.sizeVertical : 0
  readonly property int rightReserve: caelestiaStyle && barPosition === "right" ? Style.bar.sizeVertical : 0
  readonly property var m3SpringOpen: [0.34, 1.48, 0.22, 1.0, 1, 1]
  readonly property var m3DefaultEffects: [0.34, 0.8, 0.34, 1, 1, 1]
  property real drawerMorph: (root.caelestiaStyle && root.opened && panel.contentRevealed) ? 1 : 0
  Behavior on drawerMorph {
    enabled: root.caelestiaStyle
    NumberAnimation {
      duration: Style.duration(root.opened ? 360 : 175)
      easing.type: Easing.Bezier
      easing.bezierCurve: root.opened ? root.m3SpringOpen : root.m3DefaultEffects
    }
  }
  // While an app is dragged out toward the dock, the grid steps aside so the
  // dock shows through, and the app's icon follows the pointer. The grid keeps
  // the pointer for as long as the button is held, and tells the dock where it
  // is.
  property bool dragging: false
  property var dragEntry: null
  property point dragPoint
  // The app waiting on the user to confirm uninstalling it.
  property var uninstallEntry: null
  // The app whose menu is open, and where it opened.
  property var menuEntry: null
  property point menuPoint
  property string filterText: ""
  property int selectedIndex: 0
  property var apps: []

  readonly property int iconSize: Math.round(56 * Style.fontScale)
  readonly property int labelHeight: Math.ceil(labelMetrics.height) * 2
  readonly property int versionHeight: Math.ceil(versionMetrics.height)
  readonly property int cellGutter: Style.spacing.sm
  readonly property int cellPadding: Style.spacing.lg
  readonly property int cellWidth: Math.round(iconSize * 2.2)
  readonly property int cellHeight: cellPadding * 2 + iconSize + Style.spacing.md + labelHeight + Style.spacing.xs + versionHeight
  readonly property int maxColumns: 7
  readonly property int visibleRows: 4
  readonly property int borderWidth: Math.max(1, Style.space(2))
  readonly property int contentMargin: Style.spacing.panelPadding
  readonly property int inset: contentMargin + borderWidth
  readonly property int headerHeight: Math.max(Style.space(36), Style.font.heading + Style.spacing.controlPaddingY * 2)
  readonly property int headerSpacing: Style.spacing.xl
  readonly property int screenMargin: Style.space(40)

  // The card fits whole columns, and the grid sits centered in it so any
  // leftover width splits evenly on both sides.
  readonly property int cardWidth: root.caelestiaStyle
    ? Math.min(panel.width - root.leftReserve - root.rightReserve - Style.space(88), maxColumns * cellWidth + inset * 2)
    : Math.min(panel.width - screenMargin * 2, maxColumns * cellWidth + inset * 2)
  readonly property int columns: Math.max(1, Math.floor((cardWidth - inset * 2) / cellWidth))
  readonly property int gridWidth: columns * cellWidth
  readonly property int cardHeight: root.caelestiaStyle
    ? Math.min(Math.round(panel.height * 0.56), inset * 2 + headerHeight + headerSpacing + 3 * cellHeight)
    : Math.min(panel.height - screenMargin * 2, inset * 2 + headerHeight + headerSpacing + visibleRows * cellHeight)

  Timer {
    id: closeHideTimer
    interval: Style.duration(185)
    repeat: false
    onTriggered: root.panelShown = false
  }

  function open() {
    closeHideTimer.stop()
    root.selectedIndex = 0
    if (root.appLibrary) {
      root.appLibrary.refreshIcons()
      if (typeof root.appLibrary.refreshVersions === "function") root.appLibrary.refreshVersions()
    }
    // The cells from last time are reused when nothing changed, so the grid
    // opens with its icons already drawn.
    if (root.appsStale || root.filterText !== "" || root.apps.length === 0) {
      root.filterText = ""
      root.rebuild()
    } else {
      grid.positionViewAtBeginning()
    }
    root.panelShown = true
    root.opened = true
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function close() {
    var wasDragging = root.dragging
    if (wasDragging && root.dock) root.dock.endExternalDrag()
    root.opened = false
    root.uninstallEntry = null
    root.dragging = false
    root.dragEntry = null
    root.menuEntry = null
    if (!root.caelestiaStyle || wasDragging || Style.reduceMotion) {
      closeHideTimer.stop()
      root.panelShown = false
    } else {
      closeHideTimer.restart()
    }
  }

  function dragTo(entry, point) {
    if (!root.dragging) {
      root.menuEntry = null
      root.dragEntry = entry
      root.dragging = true
    }
    root.dragPoint = point
    if (root.dock) root.dock.moveExternalDrag(panel.screen, point.x, point.y)
  }

  function dropDrag() {
    var entry = root.dragEntry
    if (entry && root.dock) root.dock.dropExternalDrag(panel.screen, root.dragPoint.x, root.dragPoint.y, String(entry.id || ""))
    root.close()
  }

  function requestUninstall(entry) {
    if (!entry) return
    root.menuEntry = null
    uninstallConfirm.selectedIndex = 1
    root.uninstallEntry = entry
  }

  function cancelUninstall() {
    root.uninstallEntry = null
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function confirmUninstall() {
    var entry = root.uninstallEntry
    root.uninstallEntry = null
    // The grid stays open: the app drops out of it once it is gone, and only
    // an uninstall that needs a terminal closes it.
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
    if (entry && root.appLibrary) root.appLibrary.remove(entry.id, root.appLibrary.entryName(entry))
  }

  function openMenu(entry, point) {
    root.menuEntry = entry
    root.menuPoint = point
  }

  function toggle() {
    if (root.opened) root.close()
    else root.open()
  }

  function rebuild() {
    root.appsStale = false
    var rows = root.appLibrary ? root.appLibrary.sortedEntries(root.filterText) : []
    root.apps = rows.map(function(row) { return row.entry })
    root.selectedIndex = Math.max(0, Math.min(root.selectedIndex, root.apps.length - 1))
    grid.positionViewAtBeginning()
  }

  // Apps came or went while the grid is open: keep the user where they were.
  function refresh() {
    var position = grid.contentY
    root.rebuild()
    grid.forceLayout()
    grid.contentY = Math.max(0, Math.min(position, grid.contentHeight - grid.height))
  }

  function setFilter(text) {
    root.filterText = text
    root.selectedIndex = 0
    root.rebuild()
  }

  function select(delta) {
    if (root.apps.length === 0) return
    root.selectedIndex = Math.max(0, Math.min(root.apps.length - 1, root.selectedIndex + delta))
    grid.positionViewAtIndex(root.selectedIndex, GridView.Contain)
  }

  function launch(index) {
    var entry = root.apps[index]
    if (!entry || !root.appLibrary) return
    root.close()
    if (root.dock) root.dock.launchEntry(entry)
    else root.appLibrary.launch(entry.id, root.appLibrary.entryName(entry))
  }

  FontMetrics {
    id: labelMetrics
    font.family: Style.font.menuFamily
    font.pixelSize: Style.font.body
  }

  FontMetrics {
    id: versionMetrics
    font.family: Style.font.menuFamily
    font.pixelSize: Style.font.caption
  }

  // Apps installed or removed while the grid is closed are picked up when it
  // next opens.
  property bool appsStale: false

  Connections {
    target: root.appLibrary
    function onAppsChanged() {
      if (root.opened) root.refresh()
      else root.appsStale = true
    }
    function onRemovalNeedsTerminal() {
      if (root.opened) root.close()
    }
  }

  OverlayWindow {
    id: panel
    shown: root.caelestiaStyle ? root.panelShown : root.opened
    shownKeyboardFocus: root.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: (!root.caelestiaStyle || root.opened) ? null : closingPassThroughRegion
    Region {
      id: closingPassThroughRegion
    }
    WlrLayershell.namespace: "omarchy-dock-apps"
    Rectangle {
      anchors.fill: parent
      color: Commons.Color.menu.scrim
      opacity: root.dragging ? 0 : (root.caelestiaStyle ? caelestiaDrawerClip.clampedMorph : 1)

      Behavior on opacity {
        id: scrimFade
        enabled: !root.caelestiaStyle
        NumberAnimation { duration: Style.duration(scrimFade.targetValue > 0 ? 150 : 100); easing.type: Easing.OutCubic }
      }
    }

    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      onClicked: {
        if (root.menuEntry) root.menuEntry = null
        else root.close()
      }
    }

    // Opt-in Caelestia bottom-edge fused GPU SDF drawer surface.
    Item {
      id: caelestiaDrawerClip
      readonly property int sideEar: Style.space(28)
      readonly property int bounceRoom: Style.space(44)
      readonly property real clampedMorph: Math.min(1, Math.max(0, root.drawerMorph))
      readonly property real slideY: Math.round(bounceRoom + root.cardHeight * (1 - root.drawerMorph))
      readonly property real midPulse: Math.sin(clampedMorph * Math.PI)
      readonly property real bouncePull: Math.max(0, root.drawerMorph - 1.0)
      readonly property real jellyX: Math.max(0.90, 1.0 - 0.022 * midPulse - 0.35 * bouncePull)
      readonly property real jellyY: Math.min(1.13, 1.0 + 0.050 * midPulse + 0.95 * bouncePull)

      width: root.cardWidth + sideEar * 2
      height: root.cardHeight + bounceRoom
      x: Math.round(root.leftReserve + (panel.width - root.leftReserve - root.rightReserve - width) / 2)
      y: panel.height - height
      clip: true
      visible: root.caelestiaStyle && !root.dragging && root.drawerMorph > 0.005

      ShaderEffect {
        id: caelestiaGridShader
        anchors.fill: parent
        blending: true
        opacity: Math.min(1, Math.max(0, caelestiaDrawerClip.clampedMorph * 1.45))

        property real smoothK: Style.space(26)
        property real cornerR: Style.space(24)
        property real edgeSide: 3.0
        property vector2d itemSize: Qt.vector2d(width, height)
        property vector2d deform: Qt.vector2d(caelestiaDrawerClip.jellyX, caelestiaDrawerClip.jellyY)
        property vector4d panelRect: Qt.vector4d(
          caelestiaDrawerClip.sideEar,
          caelestiaDrawerClip.slideY,
          root.cardWidth,
          root.cardHeight + 6
        )
        property color fillColor: Qt.rgba(Commons.Color.bar.background.r, Commons.Color.bar.background.g, Commons.Color.bar.background.b, root.frostedGrid ? 0.42 : 1.0)
        property color rimColor: Qt.rgba(0, 0, 0, 0)

        vertexShader: Qt.resolvedUrl("shaders/caelestia_blob.vert.qsb")
        fragmentShader: Qt.resolvedUrl("shaders/caelestia_blob.frag.qsb")
      }
    }

    BorderSurface {
      id: card
      width: root.cardWidth
      height: root.cardHeight
      x: root.caelestiaStyle
        ? (caelestiaDrawerClip.x + caelestiaDrawerClip.sideEar)
        : Math.round((panel.width - width) / 2)
      y: root.caelestiaStyle
        ? (caelestiaDrawerClip.y + caelestiaDrawerClip.slideY)
        : Math.round((panel.height - height) / 2)
      radius: Math.max(Style.cornerRadius, Style.space(22))
      color: root.caelestiaStyle ? "transparent" : Commons.Color.bar.background
      borderSpec: root.caelestiaStyle ? Border.none : Border.flat(Util.alpha(Commons.Color.bar.text, 0.12), 1)
      padding: root.contentMargin
      clip: root.caelestiaStyle
      opacity: root.dragging ? 0 : (root.caelestiaStyle ? Math.min(1, Math.max(0, caelestiaDrawerClip.clampedMorph * 1.4)) : 1)

      Behavior on opacity {
        id: cardFade
        enabled: !root.caelestiaStyle
        NumberAnimation { duration: Style.duration(cardFade.targetValue > 0 ? 150 : 100); easing.type: Easing.OutCubic }
      }

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: root.menuEntry = null
      }

      ConfirmDialog {
        id: uninstallConfirm

        anchors.fill: parent
        opened: !!root.uninstallEntry
        z: 10
        message: Commons.I18n.t("common.uninstallConfirm").arg(root.uninstallEntry && root.appLibrary ? root.appLibrary.entryName(root.uninstallEntry) : "")
        confirmText: Commons.I18n.t("common.uninstall")
        background: Commons.Color.menu.background
        foreground: Commons.Color.menu.text
        scrim: Commons.Color.menu.scrim
        selectedBackground: Commons.Color.menu.selectedBackground
        selectedText: Commons.Color.menu.selectedText
        fontFamily: Style.font.menuFamily
        cornerRadius: Style.cornerRadius
        onCanceled: root.cancelUninstall()
        onConfirmed: root.confirmUninstall()
      }

      Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true

        Keys.priority: Keys.BeforeItem
        Keys.onPressed: function(event) {
          if (root.uninstallEntry) {
            if (uninstallConfirm.handleKey(event)) event.accepted = true
            return
          }
          if (event.key === Qt.Key_Delete) {
            root.requestUninstall(root.apps[root.selectedIndex])
          } else if (event.key === Qt.Key_Escape) {
            if (root.menuEntry) root.menuEntry = null
            else if (root.filterText) root.setFilter("")
            else root.close()
          } else if (Util.editsFilter(event, root.filterText)) {
            root.setFilter(Util.editedFilter(event, root.filterText))
          } else if (Util.readingKey(event) === Qt.Key_Left) {
            root.select(-1)
          } else if (Util.readingKey(event) === Qt.Key_Right) {
            root.select(1)
          } else if (event.key === Qt.Key_Up) {
            root.select(-root.columns)
          } else if (event.key === Qt.Key_Down) {
            root.select(root.columns)
          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            root.launch(root.selectedIndex)
          } else if (event.text && event.text.length === 1 && event.text.charCodeAt(0) >= 32 && event.text.charCodeAt(0) !== 127) {
            root.setFilter(root.filterText + event.text)
          } else {
            return
          }
          event.accepted = true
        }
      }

      Column {
        width: root.gridWidth
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: card.contentTopInset
        anchors.bottomMargin: card.contentBottomInset
        spacing: root.headerSpacing

        Rectangle {
          x: root.cellGutter
          width: parent.width - root.cellGutter * 2
          height: root.headerHeight
          radius: height / 2
          color: Util.alpha(Commons.Color.menu.text, 0.08)

          Text {
            id: searchGlyph
            visible: root.caelestiaStyle
            anchors.left: parent.left
            anchors.leftMargin: Style.spacing.controlPaddingX
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: "󰍉"
            color: root.filterText ? Commons.Color.accent : Commons.Color.menu.text
            opacity: root.filterText ? 0.95 : 0.58
            font.family: Style.font.family
            font.pixelSize: Style.font.heading
          }

          Text {
            anchors.left: root.caelestiaStyle ? searchGlyph.right : parent.left
            anchors.right: matchCountBadge.visible ? matchCountBadge.left : parent.right
            anchors.leftMargin: root.caelestiaStyle ? Style.spacing.sm : Style.spacing.controlPaddingX
            anchors.rightMargin: Style.spacing.controlPaddingX
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: root.filterText || Commons.I18n.t("dock.searchApps")
            color: Commons.Color.menu.text
            opacity: root.filterText ? 1 : 0.58
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.heading
            elide: Text.ElideRight
          }

          Rectangle {
            id: matchCountBadge
            visible: root.caelestiaStyle && root.filterText.length > 0
            anchors.right: parent.right
            anchors.rightMargin: Style.spacing.sm
            anchors.verticalCenter: parent.verticalCenter
            width: matchCountLabel.implicitWidth + Style.spacing.md * 2
            height: parent.height - Style.spacing.xs * 2
            radius: height / 2
            color: Util.alpha(Commons.Color.accent, 0.18)

            Text {
              id: matchCountLabel
              anchors.centerIn: parent
              textFormat: Text.PlainText
              text: Commons.I18n.formatNumber(root.apps.length)
              color: Commons.Color.accent
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              font.bold: true
            }
          }
        }

        Item {
          width: parent.width
          height: parent.height - root.headerHeight - parent.spacing

          GridView {
            id: grid
            objectName: "appGrid"
            anchors.fill: parent
            model: root.apps
            clip: true
            cellWidth: root.cellWidth
            cellHeight: root.cellHeight
            boundsBehavior: Flickable.StopAtBounds

            // Mouse wheels keep the grid's own scrolling.
            WheelHandler {
              acceptedDevices: PointerDevice.TouchPad
              target: null
              onWheel: function(event) {
                var bottom = grid.originY + Math.max(0, grid.contentHeight - grid.height)
                grid.contentY = Math.max(grid.originY, Math.min(bottom, grid.contentY - event.pixelDelta.y * Style.touchpadScrollFactor))
              }
            }

            delegate: Item {
              id: cell

              required property int index
              required property var modelData
              readonly property bool selected: index === root.selectedIndex
              property point pressPoint
              // A press that wanders is a drag in the making, not a click.
              property bool moved: false

              width: root.cellWidth
              height: root.cellHeight

              Image {
                id: icon
                anchors.horizontalCenter: parent.horizontalCenter
                y: root.cellPadding
                width: root.iconSize
                height: root.iconSize
                sourceSize: Qt.size(root.iconSize * 2, root.iconSize * 2)
                source: root.appLibrary ? root.appLibrary.iconSource(cell.modelData.icon) : ""
                fillMode: Image.PreserveAspectFit
                // Loaded with the cell, from Qt's image cache after the first
                // open, so icons do not pop in after the grid has appeared.
                asynchronous: false
                smooth: true
                mipmap: true
              }

              // The selection marks the app's name, not the whole cell.
              Rectangle {
                anchors.centerIn: label
                width: Math.min(cell.width - root.cellGutter * 2, label.contentWidth + Style.spacing.md * 2)
                height: label.contentHeight + Style.spacing.xs * 2
                radius: Math.max(Style.cornerRadius, Style.space(14))
                color: cell.selected ? Commons.Color.menu.selectedBackground : "transparent"
              }

              Text {
                id: label
                anchors.top: icon.bottom
                anchors.topMargin: Style.spacing.md
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width - (root.cellGutter + Style.spacing.md) * 2
                textFormat: Text.PlainText
                text: root.appLibrary ? root.appLibrary.entryName(cell.modelData) : ""
                color: cell.selected ? Commons.Color.menu.selectedText : Commons.Color.menu.text
                font.family: Style.font.menuFamily
                font.pixelSize: Style.font.body
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignTop
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
              }

              // The focused app reveals its version beneath its name.
              Text {
                anchors.top: label.bottom
                anchors.topMargin: Style.spacing.xs * 2
                anchors.horizontalCenter: parent.horizontalCenter
                width: label.width
                visible: cell.selected
                textFormat: Text.PlainText
                text: root.appLibrary && typeof root.appLibrary.version === "function" ? root.appLibrary.version(cell.modelData) : ""
                color: Commons.Color.menu.text
                opacity: 0.58
                font.family: Style.font.menuFamily
                font.pixelSize: Style.font.caption
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
              }

              MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                // The grid would otherwise take a dragging press for a scroll.
                preventStealing: true
                onContainsMouseChanged: if (containsMouse && !root.dragging && !root.menuEntry) root.selectedIndex = cell.index
                onPressed: function(event) {
                  cell.moved = false
                  cell.pressPoint = Qt.point(event.x, event.y)
                }
                onPositionChanged: function(event) {
                  if (!(pressedButtons & Qt.LeftButton)) return
                  if (!cell.moved && Math.hypot(event.x - cell.pressPoint.x, event.y - cell.pressPoint.y) > Style.space(4)) cell.moved = true
                  if (cell.moved) root.dragTo(cell.modelData, cell.mapToItem(panel.contentItem, event.x, event.y))
                }
                onReleased: function(event) {
                  if (root.dragging && event.button === Qt.LeftButton) root.dropDrag()
                }
                onCanceled: if (root.dragging) root.close()
                onClicked: function(event) {
                  if (cell.moved) return
                  root.selectedIndex = cell.index
                  if (event.button === Qt.RightButton) {
                    root.openMenu(cell.modelData, cell.mapToItem(panel.contentItem, event.x, event.y))
                    return
                  }
                  if (root.menuEntry) {
                    root.menuEntry = null
                    return
                  }
                  root.launch(cell.index)
                }
              }
            }
          }

          Text {
            anchors.centerIn: parent
            visible: root.apps.length === 0
            textFormat: Text.PlainText
            text: Commons.I18n.t("dock.noAppsMatch").arg(root.filterText)
            color: Commons.Color.menu.text
            opacity: 0.7
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.title
          }
        }
      }
    }
    // The dragged app's icon, under the pointer.
    Image {
      visible: root.dragging && !!root.dragEntry
      x: root.dragPoint.x - width / 2
      y: root.dragPoint.y - height / 2
      width: root.iconSize
      height: root.iconSize
      sourceSize: Qt.size(root.iconSize * 2, root.iconSize * 2)
      source: root.dragEntry && root.appLibrary ? root.appLibrary.iconSource(root.dragEntry.icon) : ""
      fillMode: Image.PreserveAspectFit
      smooth: true
      mipmap: true
    }

    // Right-click on an app: open it, or keep it in the dock or take it out.
    BorderSurface {
      id: menu
      objectName: "appGridMenu"

      readonly property var entry: root.menuEntry
      readonly property bool pinned: !!entry && !!root.dock && root.dock.isPinned(String(entry.id || ""))

      visible: !!entry && !root.dragging
      width: Math.max(Style.space(160), menuColumn.implicitWidth) + padding * 2
      height: menuColumn.implicitHeight + padding * 2
      // Opens along the reading direction from the pointer.
      x: LayoutMirroring.enabled
        ? Math.max(Style.gapsOut, root.menuPoint.x - width)
        : Math.min(root.menuPoint.x, panel.width - width - Style.gapsOut)
      y: Math.min(root.menuPoint.y, panel.height - height - Style.gapsOut)
      radius: Style.cornerRadius
      color: Commons.Color.popups.background
      borderSpec: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, Style.normalBorderWidth)
      padding: Style.spacing.sm

      MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
      }

      Column {
        id: menuColumn
        x: menu.contentLeftInset
        y: menu.contentTopInset
        width: menu.width - menu.contentLeftInset - menu.contentRightInset

        MenuRow {
          text: Commons.I18n.t("dock.open")
          onTriggered: {
            var entry = menu.entry
            root.close()
            if (entry && root.dock) root.dock.launchEntry(entry)
            else if (entry && root.appLibrary) root.appLibrary.launch(entry.id, root.appLibrary.entryName(entry))
          }
        }

        MenuRow {
          visible: !!root.dock
          text: menu.pinned ? Commons.I18n.t("dock.removeFromDock") : Commons.I18n.t("dock.keepInDock")
          onTriggered: {
            if (root.dock && menu.entry) root.dock.setPinned(String(menu.entry.id || ""), !menu.pinned)
            root.menuEntry = null
          }
        }

        MenuRow {
          text: Commons.I18n.t("dock.uninstall")
          onTriggered: root.requestUninstall(menu.entry)
        }
      }
    }
  }

  component MenuRow: Rectangle {
    id: row

    property string text: ""
    signal triggered()

    width: parent ? parent.width : 0
    height: visible ? Style.spacing.popupRowHeight : 0
    radius: Style.cornerRadius
    color: rowMouse.containsMouse ? Style.hoverFill : "transparent"

    Text {
      anchors.verticalCenter: parent.verticalCenter
      anchors.left: parent.left
      anchors.leftMargin: Style.spacing.controlPaddingX
      textFormat: Text.PlainText
      text: row.text
      color: Commons.Color.popups.text
      font.family: Style.font.family
      font.pixelSize: Style.font.body
    }

    MouseArea {
      id: rowMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: row.triggered()
    }
  }
}
