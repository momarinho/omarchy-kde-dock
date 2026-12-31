import QtQuick
import Quickshell.Hyprland
import qs.Commons
import qs.Commons as Commons

Item {
  id: shelfLayer
  anchors.fill: parent

  property var dockWindow: null
  property Item bodyItem: null
  readonly property alias shelf: shelf
  readonly property alias extendHitArea: extendHitArea
  readonly property alias floatingPeekButton: floatingPeekButton
  readonly property bool extendHovered: extendMouse.containsMouse
  readonly property bool peekHovered: (floatingPeekButton.visible && floatingPeekMouse.containsMouse) || (extendedPeekButton.visible && extendedPeekMouse.containsMouse)

  // A glassy dock stands its icons on a see-through shelf of the theme's
  // background, which Hyprland blurs behind (the dock-glassy toggle, as for a
  // glassy bar); a clear one leaves them bare on whatever is under them. An
  // auto dock goes by its workspace having a window and not by what the
  // dock is over: any choice made by that was wrong on some dockWindow.
  //
  // The shelf belongs to the dock, and slides and dims with it. It wraps the
  // icons and not the slots the icons sit in, so it is slim and stands clear
  // of the screen edge, with more room past the ends than across: equal
  // room looks tighter at the ends, where the icons' own shapes fall away.
  // Along a side it is as wide as the slots: icons are as wide as they get
  // more often than as tall, and a slim shelf pinches them.
  Rectangle {
    readonly property int inset: dockWindow.iconInset - Style.spacing.sm
    readonly property int past: Style.spacing.xxs
    readonly property bool hasIntegratedPeek: !dockWindow.extend && dockWindow.showDesktopButton
    readonly property int peekSize: hasIntegratedPeek ? Style.space(18) : 0

    id: shelf

    // The window that makes an auto dock glassy can also send the dock
    // off, and the shelf would flash onto it as it left. A dock on its way out
    // stays as it was, and has the shelf the next time it comes. Asked once
    // everything the window changes has settled, in whichever order the
    // bindings update.
    property bool on: false
    readonly property bool leaving: dockWindow.tucked && bodyItem.tuck < bodyItem.tuckTarget

    function place() {
      if (!(dockWindow.glassy && leaving)) on = dockWindow.glassy
    }

    onLeavingChanged: place()
    Component.onCompleted: place()

    Connections {
      target: window
      function onGlassyChanged() { Qt.callLater(shelf.place) }
    }

    visible: on && dockWindow.present && bodyItem.tuck < dockWindow.slotSize + dockWindow.gap
    opacity: bodyItem.opacity
    color: Util.alpha(Commons.Color.bar.background, 0.88)
    border.width: dockWindow.extend ? 0 : 1
    border.color: Util.alpha(Commons.Color.bar.text, 0.11)
    radius: dockWindow.extend ? 0 : Math.round(dockWindow.slotSize * 0.36)
    x: dockWindow.extend
      ? (dockWindow.position === "left" ? -bodyItem.tuck : dockWindow.position === "right" ? dockWindow.width - dockWindow.slotSize - dockWindow.gap + bodyItem.tuck : 0)
      : (dockWindow.vertical ? bodyItem.x + dockWindow.leftInset : bodyItem.x - past)
    y: dockWindow.extend
      ? (dockWindow.position === "top" ? -bodyItem.tuck : dockWindow.position === "bottom" ? dockWindow.height - dockWindow.slotSize - dockWindow.gap + bodyItem.tuck : 0)
      : (dockWindow.vertical ? bodyItem.y - past : bodyItem.y + dockWindow.topInset + inset)
    width: dockWindow.extend
      ? (dockWindow.vertical ? dockWindow.slotSize + dockWindow.gap : dockWindow.width)
      : (dockWindow.vertical ? dockWindow.slotSize : bodyItem.width + past * 2 + peekSize)
    height: dockWindow.extend
      ? (dockWindow.vertical ? dockWindow.height : dockWindow.slotSize + dockWindow.gap)
      : (dockWindow.vertical ? bodyItem.height + past * 2 + peekSize : dockWindow.slotSize - inset * 2)

    // Seamless integrated "Peek at Desktop" end-cap following the exact pill curvature.
    Item {
      id: integratedPeekCap
      visible: shelf.hasIntegratedPeek
      x: dockWindow.vertical ? 1 : shelf.width - shelf.peekSize - 1
      y: dockWindow.vertical ? shelf.height - shelf.peekSize - 1 : 1
      width: dockWindow.vertical ? shelf.width - 2 : shelf.peekSize
      height: dockWindow.vertical ? shelf.peekSize : shelf.height - 2
      clip: true

      // Rounded fill matching shelf's inner corner radius (flat on the divider side).
      Rectangle {
        readonly property real innerR: Math.max(0, shelf.radius - 1)
        x: dockWindow.vertical ? 0 : -innerR
        y: dockWindow.vertical ? -innerR : 0
        width: dockWindow.vertical ? parent.width : parent.width + innerR
        height: dockWindow.vertical ? parent.height + innerR : parent.height
        radius: innerR
        color: floatingPeekMouse.containsMouse
          ? Util.alpha(Commons.Color.accent, 0.36)
          : Util.alpha(Commons.Color.bar.text, 0.05)

        Behavior on color { ColorAnimation { duration: Style.duration(110) } }
      }

      // Subtle divider separating icons from the integrated end-cap.
      Rectangle {
        x: 0
        y: dockWindow.vertical ? 0 : Math.round(parent.height * 0.22)
        width: dockWindow.vertical ? Math.round(parent.width * 0.56) : 1
        height: dockWindow.vertical ? 1 : Math.round(parent.height * 0.56)
        anchors.horizontalCenter: dockWindow.vertical ? parent.horizontalCenter : undefined
        color: floatingPeekMouse.containsMouse
          ? Util.alpha(Commons.Color.accent, 0.65)
          : Util.alpha(Commons.Color.bar.text, 0.16)

        Behavior on color { ColorAnimation { duration: Style.duration(110) } }
      }
    }
  }

  // Interactive hit area across the full extended strip so right-click and
  // hover work outside the icon slots, regardless of shelf background mode.
  Item {
    id: extendHitArea
    visible: dockWindow.extend && dockWindow.contentShown
    x: dockWindow.position === "left" ? -bodyItem.tuck : dockWindow.position === "right" ? dockWindow.width - dockWindow.slotSize - dockWindow.gap + bodyItem.tuck : 0
    y: dockWindow.position === "top" ? -bodyItem.tuck : dockWindow.position === "bottom" ? dockWindow.height - dockWindow.slotSize - dockWindow.gap + bodyItem.tuck : 0
    width: dockWindow.vertical ? dockWindow.slotSize + dockWindow.gap : dockWindow.width
    height: dockWindow.vertical ? dockWindow.height : dockWindow.slotSize + dockWindow.gap

    MouseArea {
      id: extendMouse
      anchors.fill: parent
      hoverEnabled: true
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      onContainsMouseChanged: {
        if (containsMouse && dockWindow.dock && (dockWindow.dock.visibility === "dodge" || dockWindow.dock.visibility === "dodge-active")) Hyprland.refreshToplevels()
        if (!containsMouse && dockWindow.autohide) dockWindow.restartHideTimer()
      }
      onClicked: function(event) {
        if (event.button === Qt.RightButton) {
          dockWindow.menuPoint = extendHitArea.mapToItem(dockWindow.contentItem, event.x, event.y)
          dockWindow.openSettingsMenu(null)
          return
        }
        dockWindow.closeMenu()
      }
      onDoubleClicked: function(event) {
        if (event.button === Qt.LeftButton && dockWindow.dock) {
          dockWindow.dock.cycleBackground()
          event.accepted = true
        }
      }
    }

    // KDE-style "Peek at Desktop" strip pinned to the far edge of the extended dock.
    Item {
      id: extendedPeekButton
      visible: dockWindow.showDesktopButton
      z: 3
      x: dockWindow.vertical ? 0 : parent.width - width
      y: dockWindow.vertical ? parent.height - height : 0
      width: dockWindow.vertical ? parent.width : Style.space(12)
      height: dockWindow.vertical ? Style.space(12) : parent.height

      Rectangle {
        anchors.left: parent.left
        anchors.top: parent.top
        width: dockWindow.vertical ? parent.width : 1
        height: dockWindow.vertical ? 1 : parent.height
        color: Util.alpha(Commons.Color.bar.text, 0.28)
      }

      Rectangle {
        anchors.fill: parent
        color: extendedPeekMouse.containsMouse
          ? Util.alpha(Commons.Color.accent, 0.42)
          : Util.alpha(Commons.Color.bar.text, 0.08)
        Behavior on color { ColorAnimation { duration: Style.duration(100) } }
      }

      MouseArea {
        id: extendedPeekMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton
        onContainsMouseChanged: {
          if (containsMouse && dockWindow.dock && (dockWindow.dock.visibility === "dodge" || dockWindow.dock.visibility === "dodge-active")) Hyprland.refreshToplevels()
          if (!containsMouse && dockWindow.autohide) dockWindow.restartHideTimer()
        }
        onClicked: function(event) {
          event.accepted = true
          if (dockWindow.dock) dockWindow.dock.showDesktop()
        }
      }
    }
  }

  // Invisible input target overlapping the integrated "Peek at Desktop" end-cap
  // flush against bodyItem so there is zero dead gap between the last icon and
  // the end-cap (keeps DockWindow.qml's mask Region working without a detached pill).
  Item {
    id: floatingPeekButton
    visible: dockWindow.showDesktopButton && dockWindow.contentShown && !dockWindow.extend
    z: 2
    width: dockWindow.vertical ? dockWindow.slotSize : shelf.peekSize + shelf.past
    height: dockWindow.vertical ? shelf.peekSize + shelf.past : dockWindow.slotSize - shelf.inset * 2
    x: dockWindow.vertical
      ? bodyItem.x + dockWindow.leftInset
      : bodyItem.x + bodyItem.width
    y: dockWindow.vertical
      ? bodyItem.y + bodyItem.height
      : bodyItem.y + dockWindow.topInset + shelf.inset

    MouseArea {
      id: floatingPeekMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      acceptedButtons: Qt.LeftButton
      onContainsMouseChanged: {
        if (containsMouse && dockWindow.dock && (dockWindow.dock.visibility === "dodge" || dockWindow.dock.visibility === "dodge-active")) Hyprland.refreshToplevels()
        if (!containsMouse && dockWindow.autohide) dockWindow.restartHideTimer()
      }
      onClicked: function(event) {
        event.accepted = true
        if (dockWindow.dock) dockWindow.dock.showDesktop()
      }
    }
  }

}
