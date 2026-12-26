import QtQuick
import qs.Commons
import qs.Commons as Commons

Item {
  id: appsSlot

  property var dockWindow: null
  property bool hovered: mouse.containsMouse && dockWindow && !dockWindow.hoverStale && !dockWindow.dragging
  property bool pressed: mouse.pressed
  property alias mouse: mouse

  width: dockWindow ? dockWindow.slotSize + (dockWindow.vertical ? dockWindow.gap : 0) : 0
  height: dockWindow ? dockWindow.slotSize + (dockWindow.vertical ? 0 : dockWindow.gap) : 0

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: dockWindow && dockWindow.movingDock ? Qt.ClosedHandCursor : Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
  }

  property real displayedShift: dockWindow.insertIndex >= 0 ? -dockWindow.slotSize / 2 : 0
  property point pressPoint
  property bool dragged: false


  // Where the pointer is on the screen, which the dock's edge is chosen by.
  function screenPoint(event) {
    var at = dockWindow.origin()
    var point = appsSlot.mapToItem(dockWindow.contentItem, event.x, event.y)
    return Qt.point(at.x + point.x, at.y + point.y)
  }

  // Only the left button drags; another pressed meanwhile is no part of it.
  // A drag dropped away from the button is followed by no click to clear
  // its mark, so any press outside a drag starts clean.
  mouse.onPressed: function(event) {
    if (!dockWindow.movingDock) appsSlot.dragged = false
    if (event.button === Qt.LeftButton) appsSlot.pressPoint = Qt.point(event.x, event.y)
  }

  // Past a short way from where it was pressed, the press is a move of the
  // whole dock rather than a click. From then on the dock dims and an
  // outline shows the edge it would land on.
  mouse.onPositionChanged: function(event) {
    if (!(appsSlot.mouse.pressedButtons & Qt.LeftButton)) return
    if (!dockWindow.movingDock) {
      if (Math.hypot(event.x - appsSlot.pressPoint.x, event.y - appsSlot.pressPoint.y) < Style.space(6)) return
      dockWindow.closeMenu()
      appsSlot.dragged = true
      dockWindow.movingDock = true
    }
    dockWindow.trackMove(appsSlot.screenPoint(event))
  }

  mouse.onReleased: function(event) {
    if (!dockWindow.movingDock || event.button !== Qt.LeftButton) return
    dockWindow.trackMove(appsSlot.screenPoint(event))
    var edge = dockWindow.dock ? dockWindow.dock.moveEdge : ""
    dockWindow.endMove()
    if (edge && edge !== dockWindow.position) dockWindow.moveTo(edge)
    else if (dockWindow.autohide) dockWindow.restartHideTimer()
  }

  mouse.onCanceled: {
    dockWindow.endMove()
    if (dockWindow.autohide) dockWindow.restartHideTimer()
  }

  Behavior on displayedShift {
    enabled: dockWindow.animateShifts
    NumberAnimation { duration: Style.duration(150); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
  }

  transform: Translate {
    x: dockWindow.vertical ? 0 : appsSlot.displayedShift
    y: dockWindow.vertical ? appsSlot.displayedShift : 0
  }

  mouse.onClicked: function(event) {
    // A drag ends in a release over the button, which is not a click on it.
    if (appsSlot.dragged) {
      appsSlot.dragged = false
      return
    }
    if (event.button === Qt.RightButton) {
      dockWindow.openSettingsMenu(appsSlot)
      return
    }
    dockWindow.closeMenu()
    if (dockWindow.dock) dockWindow.dock.openApps()
  }

  // A grid of app squares reads as "all apps" in any icon theme. Drawn
  // rather than taken from a font, so its edges stay crisp on the
  // transparent dock and it fills its slot like the app icons beside it.
  Item {
    x: dockWindow.leftInset + dockWindow.iconInset
    y: dockWindow.topInset + dockWindow.iconInset
    width: dockWindow.iconSize
    height: dockWindow.iconSize
    scale: appsSlot.hovered ? 1.15 : 1
    transformOrigin: dockWindow.popOrigin

    Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

    Grid {
      // Snapped to device pixels, so a scaled display can use its half steps.
      readonly property real square: Math.round(dockWindow.iconSize * 0.185 * Screen.devicePixelRatio) / Screen.devicePixelRatio
      // A theme change fades it with the bar's palette.
      property color tint: Commons.Color.bar.text

      Behavior on tint { ColorAnimation { duration: Style.duration(250); easing.type: Easing.OutCubic } }

      anchors.centerIn: parent
      columns: 3
      spacing: Math.round(dockWindow.iconSize * 0.09)

      Repeater {
        model: 9

        delegate: Rectangle {
          width: parent.square
          height: parent.square
          radius: Math.max(1, Math.round(parent.square * 0.2))
          color: parent.tint
        }
      }
    }
  }
}
