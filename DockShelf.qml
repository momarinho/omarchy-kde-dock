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

    visible: (on || (dockWindow.caelestiaStyle && dockWindow.dock && dockWindow.dock.background !== "none")) && dockWindow.present && bodyItem.tuck < dockWindow.slotSize + dockWindow.gap
    opacity: bodyItem.opacity
    color: (dockWindow.caelestiaStyle && !dockWindow.extend)
      ? "transparent"
      : (dockWindow.caelestiaStyle ? Qt.rgba(Commons.Color.bar.background.r, Commons.Color.bar.background.g, Commons.Color.bar.background.b, 1.0) : Util.alpha(Commons.Color.bar.background, 0.88))
    border.width: (dockWindow.extend || dockWindow.caelestiaStyle) ? 0 : 1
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

    // Subtle Caelestia inner hairline along the window-facing edge of an extended dock.
    Rectangle {
      visible: dockWindow.caelestiaStyle && dockWindow.extend
      x: dockWindow.position === "right" ? 0 : (dockWindow.position === "left" ? parent.width - 1 : 0)
      y: dockWindow.position === "bottom" ? 0 : (dockWindow.position === "top" ? parent.height - 1 : 0)
      width: dockWindow.vertical ? 1 : parent.width
      height: dockWindow.vertical ? parent.height : 1
      color: Util.alpha(Commons.Color.bar.text, 0.10)
    }

    // Matching Caelestia tonal capsule hugging the icon group inside an extended dock.
    Rectangle {
      visible: dockWindow.caelestiaStyle && dockWindow.extend
      readonly property int pillPadX: Style.space(8)
      readonly property int pillInset: Math.max(Style.space(4), dockWindow.iconInset - Style.spacing.sm + 1)
      x: dockWindow.vertical
        ? pillInset
        : (bodyItem.x - pillPadX)
      y: dockWindow.vertical
        ? (bodyItem.y - pillPadX)
        : (dockWindow.position === "bottom"
          ? (dockWindow.topInset + pillInset)
          : (dockWindow.topInset + pillInset))
      width: dockWindow.vertical
        ? (parent.width - pillInset * 2)
        : (bodyItem.width + pillPadX * 2)
      height: dockWindow.vertical
        ? (bodyItem.height + pillPadX * 2)
        : (parent.height - pillInset * 2)
      radius: Math.min(width, height) / 2
      color: Util.alpha(Commons.Color.bar.text, 0.055)
      border.width: 1
      border.color: Util.alpha(Commons.Color.bar.text, 0.09)
    }

    // Seamless integrated "Peek at Desktop" end-cap following the exact pill curvature.
    Item {
      id: integratedPeekCap
      visible: shelf.hasIntegratedPeek
      x: dockWindow.vertical ? 1 : shelf.width - shelf.peekSize - 1
      y: dockWindow.vertical ? shelf.height - shelf.peekSize - 1 : 1
      width: dockWindow.vertical ? shelf.width - 2 : shelf.peekSize
      height: dockWindow.vertical ? shelf.peekSize : shelf.height - 2
      clip: true

      // Rounded fill matching shelf's inner corner radius (non-Caelestia mode).
      Rectangle {
        visible: !dockWindow.caelestiaStyle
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

  // Exact SDF-masked hover highlight for the Show Desktop end-cap in Caelestia
  // style: reuses the exact same shader geometry clipped right at the divider
  // so it follows BOTH the rounded outer corner and the concave smin fillet.
  Item {
    id: caelestiaPeekHighlightClip
    z: -0.5
    clip: true
    visible: caelestiaDockShader.visible && shelf.hasIntegratedPeek && opacity > 0.01
    opacity: floatingPeekMouse.containsMouse ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

    x: dockWindow.vertical ? caelestiaDockShader.x : (shelf.x + shelf.width - shelf.peekSize - 1)
    y: dockWindow.vertical ? (shelf.y + shelf.height - shelf.peekSize - 1) : caelestiaDockShader.y
    width: dockWindow.vertical
      ? caelestiaDockShader.width
      : Math.max(0, (caelestiaDockShader.x + caelestiaDockShader.width) - x)
    height: dockWindow.vertical
      ? Math.max(0, (caelestiaDockShader.y + caelestiaDockShader.height) - y)
      : caelestiaDockShader.height

    ShaderEffect {
      blending: true
      x: caelestiaDockShader.x - parent.x
      y: caelestiaDockShader.y - parent.y
      width: caelestiaDockShader.width
      height: caelestiaDockShader.height

      property real smoothK: caelestiaDockShader.smoothK
      property real cornerR: caelestiaDockShader.cornerR
      property real edgeSide: caelestiaDockShader.edgeSide
      property vector2d itemSize: caelestiaDockShader.itemSize
      property vector2d deform: caelestiaDockShader.deform
      property vector4d panelRect: caelestiaDockShader.panelRect
      property color fillColor: Util.alpha(Commons.Color.accent, 0.34)
      property color rimColor: Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.55)

      vertexShader: caelestiaDockShader.vertexShader
      fragmentShader: caelestiaDockShader.fragmentShader
    }
  }

  // Optional Caelestia GPU SDF blob surface (enabled with "caelestia": true in
  // shell.json). Melts the dock into the screen edge/4px frame with circular
  // smin tangent fillets and velocity-driven jelly deformation.
  ShaderEffect {
    id: caelestiaDockShader
    z: -1
    blending: true
    visible: dockWindow.caelestiaStyle && !dockWindow.extend && dockWindow.dock && dockWindow.dock.background !== "none" && dockWindow.present && bodyItem.tuck < dockWindow.slotSize + dockWindow.gap
    opacity: shelf.opacity

    readonly property real pad: Style.space(28)
    readonly property real startPad: (dockWindow.caelestiaStyle && !dockWindow.vertical) ? Style.space(6) : 0
    readonly property int edgeBleed: 4
    readonly property real maxTuck: Math.max(1, dockWindow.slotSize + dockWindow.gap)
    readonly property real tuckRatio: bodyItem.tuck / maxTuck
    readonly property real clampedTuck: Math.min(1, Math.max(0, tuckRatio))
    readonly property real midPulse: Math.sin(clampedTuck * Math.PI)
    readonly property real bouncePull: Math.max(0, -tuckRatio)
    readonly property real majorJelly: Math.min(1.13, 1.0 + 0.050 * midPulse + 0.90 * bouncePull)
    readonly property real minorJelly: Math.max(0.90, 1.0 - 0.022 * midPulse - 0.25 * bouncePull)

    readonly property real shelfTop: shelf.y
    readonly property real shelfBottom: dockWindow.height - shelf.y
    readonly property real shelfLeft: shelf.x
    readonly property real shelfRight: dockWindow.width - shelf.x

    x: dockWindow.position === "left" ? 0
      : (dockWindow.position === "right" ? Math.max(0, dockWindow.width - shelfRight - pad)
      : Math.max(0, shelf.x - startPad - pad))
    y: dockWindow.position === "top" ? 0
      : (dockWindow.position === "bottom" ? Math.max(0, dockWindow.height - Math.max(0, shelfBottom) - pad)
      : Math.max(0, shelf.y - pad))
    width: dockWindow.vertical
      ? Math.max(1, (dockWindow.position === "left" ? Math.max(0, shelf.x + shelf.width) : Math.max(0, shelfRight)) + pad)
      : Math.min(dockWindow.width - x, shelf.width + startPad + pad * 2)
    height: dockWindow.vertical
      ? Math.min(dockWindow.height - y, shelf.height + pad * 2)
      : Math.max(1, (dockWindow.position === "top" ? Math.max(0, shelf.y + shelf.height) : Math.max(0, shelfBottom)) + pad)

    property real smoothK: Style.space(22)
    property real cornerR: Style.space(18)
    property real edgeSide: dockWindow.position === "left" ? 0.0
      : (dockWindow.position === "right" ? 1.0
      : (dockWindow.position === "top" ? 2.0 : 3.0))
    property vector2d itemSize: Qt.vector2d(width, height)
    property vector2d deform: dockWindow.vertical
      ? Qt.vector2d(majorJelly, minorJelly)
      : Qt.vector2d(minorJelly, majorJelly)
    property vector4d panelRect: dockWindow.position === "left"
      ? Qt.vector4d(-edgeBleed, shelf.y - y, Math.max(0, shelf.x + shelf.width) + edgeBleed, shelf.height)
      : (dockWindow.position === "right"
        ? Qt.vector4d(shelf.x - x, shelf.y - y, (dockWindow.width - shelf.x) + edgeBleed, shelf.height)
        : (dockWindow.position === "top"
          ? Qt.vector4d(shelf.x - startPad - x, -edgeBleed, shelf.width + startPad, Math.max(0, shelf.y + shelf.height) + edgeBleed)
          : Qt.vector4d(shelf.x - startPad - x, shelf.y - y, shelf.width + startPad, (dockWindow.height - shelf.y) + edgeBleed)))
    property color fillColor: Qt.rgba(Commons.Color.bar.background.r, Commons.Color.bar.background.g, Commons.Color.bar.background.b, 1.0)
    property color rimColor: Qt.rgba(Commons.Color.bar.text.r, Commons.Color.bar.text.g, Commons.Color.bar.text.b, 0.12)

    vertexShader: Qt.resolvedUrl("shaders/caelestia_blob.vert.qsb")
    fragmentShader: Qt.resolvedUrl("shaders/caelestia_blob.frag.qsb")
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
        x: dockWindow.vertical ? Math.round((parent.width - width) / 2) : 0
        y: dockWindow.vertical ? 0 : Math.round((parent.height - height) / 2)
        width: dockWindow.vertical ? (dockWindow.caelestiaStyle ? Math.round(parent.width * 0.52) : parent.width) : 1
        height: dockWindow.vertical ? 1 : (dockWindow.caelestiaStyle ? Math.round(parent.height * 0.52) : parent.height)
        color: extendedPeekMouse.containsMouse
          ? Util.alpha(Commons.Color.accent, 0.65)
          : Util.alpha(Commons.Color.bar.text, dockWindow.caelestiaStyle ? 0.16 : 0.28)
      }

      Rectangle {
        anchors.fill: parent
        color: extendedPeekMouse.containsMouse
          ? Util.alpha(Commons.Color.accent, dockWindow.caelestiaStyle ? 0.30 : 0.42)
          : (dockWindow.caelestiaStyle ? "transparent" : Util.alpha(Commons.Color.bar.text, 0.08))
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
