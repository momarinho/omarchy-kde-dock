import QtQuick
import qs.Commons
import qs.Commons as Commons
import "DockModel.js" as DockModel

Item {
  id: appSlot

  property var dockWindow: null
  property Item bodyItem: null
  property var shelfItem: null
  property int slotCount: 0

  property bool hovered: mouse.containsMouse && dockWindow && !dockWindow.hoverStale && !dockWindow.dragging
  property bool pressed: mouse.pressed
  property alias mouse: mouse

  width: dockWindow ? dockWindow.slotSize + (dockWindow.vertical ? dockWindow.gap : 0) : 0
  height: dockWindow ? dockWindow.slotSize + (dockWindow.vertical ? 0 : dockWindow.gap) : 0

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
  }

  required property int index
  required property string key
  readonly property var modelData: dockWindow.dock ? dockWindow.dock.itemFor(key) : null
  readonly property bool launching: !!dockWindow.dock && dockWindow.dock.isLaunching(key)
  readonly property bool lifted: dockWindow.dragIndex === index
  readonly property int windowCount: modelData && modelData.windows ? modelData.windows.length : 0
  readonly property bool anyActivated: {
    if (!modelData || !modelData.windows) return false
    for (var i = 0; i < modelData.windows.length; i++) {
      if (modelData.windows[i].toplevel && modelData.windows[i].toplevel.activated) return true
    }
    return false
  }
  readonly property bool showSeparator: !!dockWindow.dock && dockWindow.dock.isFirstUnpinned(index) && !dockWindow.dragging && dockWindow.insertIndex < 0
  property point pressPoint
  property bool dragged: false
  property real pulse: 1
  property double lastWheelAt: 0

  onHoveredChanged: {
    if (hovered && appSlot.windowCount > 0 && dockWindow.windowPreviews) {
      dockWindow.requestPreview(appSlot.modelData, appSlot)
    } else if (!hovered && (dockWindow.previewSlot === appSlot || dockWindow.pendingPreviewSlot === appSlot)) {
      dockWindow.scheduleHidePreview()
    }
  }

  // Slots between where the dragged app was and where it would land step
  // aside to make room; the dragged one follows the pointer.
  readonly property real shift: dockWindow.insertIndex >= 0 ? (index >= dockWindow.insertIndex ? 1 : -1) * dockWindow.slotSize / 2
    : !dockWindow.dragging ? 0
    : lifted ? dockWindow.dragOffset
    : (dockWindow.dragIndex < index && index <= dockWindow.dropIndex) ? -dockWindow.slotSize
    : (dockWindow.dropIndex <= index && index < dockWindow.dragIndex) ? dockWindow.slotSize
    : 0
  property real displayedShift: shift

  // Only while dragging: once the drop reorders the slots, they are already
  // where they were shown.
  Behavior on displayedShift {
    enabled: dockWindow.animateShifts && ((dockWindow.dragging && !appSlot.lifted) || dockWindow.insertIndex >= 0)
    NumberAnimation { duration: Style.duration(150); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
  }

  z: lifted ? 1 : 0

  // The slot, and the pointer handling in it, stays where it is; only the
  // icon moves. Reading the pointer through a slot that moves with it would
  // feed each move back into the next.
  function bodyPoint(event) {
    return appSlot.mapToItem(bodyItem, event.x, event.y)
  }

  mouse.onPressed: function(event) {
    appSlot.dragged = false
    if (event.button === Qt.LeftButton) appSlot.pressPoint = appSlot.bodyPoint(event)
  }

  mouse.onPositionChanged: function(event) {
    if (!(appSlot.mouse.pressedButtons & Qt.LeftButton)) return
    var point = appSlot.bodyPoint(event)
    var delta = dockWindow.vertical ? point.y - appSlot.pressPoint.y : point.x - appSlot.pressPoint.x
    // A press that wanders is a drag in the making, not a click.
    if (Math.hypot(point.x - appSlot.pressPoint.x, point.y - appSlot.pressPoint.y) > Style.space(4)) appSlot.dragged = true
    if (!dockWindow.dragging) {
      if (Math.abs(delta) < Style.space(6)) return
      dockWindow.closeMenu()
      dockWindow.closePreview()
      // The landing slot first: with the dragged slot set and no landing
      // slot yet, every slot before it would count as in between and step
      // aside for a moment.
      dockWindow.dropIndex = appSlot.index
      dockWindow.dragIndex = appSlot.index
    }
    if (!appSlot.lifted) return
    dockWindow.dragOffset = delta
    dockWindow.dropIndex = DockModel.dropIndex(appSlot.index, delta, dockWindow.slotSize, slotCount)
  }

  mouse.onReleased: function(event) {
    if (!appSlot.lifted) return
    dockWindow.dropPoint = appSlot.mapToItem(bodyItem, event.x, event.y)
    var from = dockWindow.dragIndex
    var to = dockWindow.dropIndex
    appSlot.dragged = true
    dockWindow.endDrag()
    dockWindow.dock.moveItem(from, to)
  }

  mouse.onCanceled: if (appSlot.lifted) dockWindow.endDrag()

  mouse.onClicked: function(event) {
    // A drag ends in a release over the app, which is not a click on it.
    if (appSlot.dragged) {
      appSlot.dragged = false
      return
    }
    if (event.button === Qt.RightButton) {
      dockWindow.openMenu(appSlot.modelData, appSlot)
      return
    }
    dockWindow.closeMenu()
    dockWindow.closePreview()
    if (event.button === Qt.MiddleButton) dockWindow.dock.launch(appSlot.modelData)
    else dockWindow.dock.activate(appSlot.modelData)
  }

  mouse.onWheel: function(wheel) {
    if (!appSlot.modelData || appSlot.windowCount < 2 || !dockWindow.dock) return
    var delta = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x
    if (delta === 0) return
    var now = Date.now()
    if (now - appSlot.lastWheelAt < 180) return
    appSlot.lastWheelAt = now
    dockWindow.dock.cycleWindow(appSlot.modelData, delta > 0 ? -1 : 1)
    wheel.accepted = true
  }

  // Subtle divider before the first unpinned running app.
  Rectangle {
    visible: appSlot.showSeparator
    z: 2
    color: Util.alpha(Commons.Color.bar.text, 0.28)
    radius: 1
    width: dockWindow.vertical ? Math.round(dockWindow.iconSize * 0.65) : 1
    height: dockWindow.vertical ? 1 : Math.round(dockWindow.iconSize * 0.65)
    x: dockWindow.vertical ? Math.round((appSlot.width - width) / 2) : 0
    y: dockWindow.vertical ? 0 : Math.round((appSlot.height - height) / 2)
  }

  // Apps are drawn in full, running or not, and one that is starting pulses.
  DockAppIcon {
    iconSize: dockWindow.iconSize
    x: dockWindow.leftInset + dockWindow.iconInset
    y: dockWindow.topInset + dockWindow.iconInset
    width: dockWindow.iconSize
    height: dockWindow.iconSize
    source: dockWindow.dock && appSlot.modelData ? dockWindow.dock.iconFor(appSlot.modelData) : ""
    opacity: appSlot.launching ? appSlot.pulse : 1
    transform: Translate {
      x: dockWindow.vertical ? 0 : appSlot.displayedShift
      y: dockWindow.vertical ? appSlot.displayedShift : 0
    }
    scale: appSlot.lifted || appSlot.hovered ? 1.15 : 1
    transformOrigin: dockWindow.popOrigin

    Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
  }

  // Multi-window running indicator (up to 4 dots, GNOME/KDE style).
  Grid {
    readonly property int edgeInset: dockWindow.extend ? 0 : shelfItem.inset

    visible: appSlot.windowCount > 0 && !appSlot.lifted
    z: 2
    columns: dockWindow.vertical ? 1 : Math.min(4, appSlot.windowCount)
    rows: dockWindow.vertical ? Math.min(4, appSlot.windowCount) : 1
    spacing: Math.max(2, Math.round(Style.spacing.xxs * 0.75))
    x: dockWindow.position === "left" ? dockWindow.leftInset + Math.round((edgeInset + dockWindow.iconInset - width) / 2)
      : dockWindow.position === "right" ? dockWindow.leftInset + Math.round((dockWindow.iconInset + dockWindow.iconSize + dockWindow.slotSize - edgeInset - width) / 2)
      : Math.round((appSlot.width - width) / 2)
    y: dockWindow.position === "top" ? dockWindow.topInset + Math.round((edgeInset + dockWindow.iconInset - height) / 2)
      : dockWindow.position === "bottom" ? (dockWindow.caelestiaStyle
        ? dockWindow.topInset + dockWindow.iconInset + dockWindow.iconSize + Math.round((dockWindow.iconInset - height) / 2) - (dockWindow.extend ? 4 : 2)
        : dockWindow.topInset + Math.round((dockWindow.iconInset + dockWindow.iconSize + dockWindow.slotSize - edgeInset - height) / 2))
      : Math.round((appSlot.height - height) / 2)
    transform: Translate {
      x: dockWindow.vertical ? 0 : appSlot.displayedShift
      y: dockWindow.vertical ? appSlot.displayedShift : 0
    }

    Repeater {
      model: Math.min(4, appSlot.windowCount)

      delegate: Rectangle {
        readonly property int dotBase: Math.max(3, Math.round(dockWindow.iconSize * 0.1))
        readonly property bool isPill: appSlot.anyActivated && appSlot.windowCount === 1
        width: dockWindow.vertical ? dotBase : (isPill ? dotBase * 2.5 : dotBase)
        height: dockWindow.vertical ? (isPill ? dotBase * 2.5 : dotBase) : dotBase
        radius: dotBase / 2
        color: appSlot.anyActivated ? Commons.Color.accent : Util.alpha(Commons.Color.bar.text, 0.55)
      }
    }
  }

  // With animations off it holds still rather than spinning through
  // zero-length steps.
  SequentialAnimation {
    running: appSlot.launching && !Style.reduceMotion
    loops: Animation.Infinite
    onRunningChanged: if (!running) appSlot.pulse = 1

    NumberAnimation { target: appSlot; property: "pulse"; from: 1; to: dockWindow.pulseOpacity; duration: Style.duration(500); easing.type: Easing.InOutSine }
    NumberAnimation { target: appSlot; property: "pulse"; to: 1; duration: Style.duration(500); easing.type: Easing.InOutSine }
  }
}
