import QtQuick
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

Rectangle {
  id: card

  property var overviewRoot: null
  property var strings: null

  required property var modelData
  required property int index

  readonly property bool selected: index === overviewRoot.selectedIndex
  readonly property bool cardHovered: cardMouse.containsMouse || pinMouse.containsMouse || closeMouse.containsMouse

  width: overviewRoot.gridMetrics.cardWidth
  height: overviewRoot.gridMetrics.thumbHeight + Style.space(52)
  radius: Style.cornerRadius
  color: selected
    ? Util.alpha(Commons.Color.accent, 0.14)
    : (cardHovered ? Util.alpha(Commons.Color.menu.background, 0.95) : Util.alpha(Commons.Color.menu.background, 0.85))
  border.width: selected || cardHovered ? 2 : 1
  border.color: selected
    ? Commons.Color.accent
    : (cardHovered ? Util.alpha(Commons.Color.accent, 0.75) : Util.alpha(Commons.Color.menu.border, 0.45))

  MouseArea {
    id: cardMouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
    onEntered: overviewRoot.selectedIndex = card.index
    onClicked: function(event) {
      event.accepted = true
      if (event.button === Qt.MiddleButton) {
        overviewRoot.closeEntry(card.modelData)
      } else if (event.button === Qt.RightButton) {
        overviewRoot.openWindowMenuFor(card.modelData)
      } else {
        overviewRoot.activateEntry(card.modelData)
      }
    }
  }

  Column {
    anchors.fill: parent
    anchors.margins: Style.space(8)
    spacing: Style.space(6)

    // Thumbnail container
    Rectangle {
      id: thumbBox
      width: parent.width
      height: overviewRoot.gridMetrics.thumbHeight
      radius: Math.max(3, Style.cornerRadius - 3)
      color: Util.alpha(Commons.Color.background, 0.85)
      clip: true

      ScreencopyView {
        id: capture
        readonly property real srcW: sourceSize.width > 0 ? sourceSize.width : thumbBox.width
        readonly property real srcH: sourceSize.height > 0 ? sourceSize.height : thumbBox.height
        readonly property real fitScale: Math.min(thumbBox.width / srcW, thumbBox.height / srcH)

        width: Math.round(srcW * fitScale)
        height: Math.round(srcH * fitScale)
        anchors.centerIn: parent
        captureSource: overviewRoot.opened && card.modelData && !card.modelData.minimized ? card.modelData.toplevel : null
        live: false
        paintCursor: false
        constraintSize: Qt.size(thumbBox.width, thumbBox.height)
        visible: hasContent
      }

      Column {
        anchors.centerIn: parent
        spacing: Style.space(6)
        visible: !capture.hasContent

        Image {
          anchors.horizontalCenter: parent.horizontalCenter
          width: Style.space(42)
          height: Style.space(42)
          source: card.modelData.iconSource || ""
          fillMode: Image.PreserveAspectFit
          asynchronous: true
          smooth: true
          mipmap: true
          opacity: card.modelData.minimized ? 0.65 : 0.9
        }

        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          textFormat: Text.PlainText
          visible: card.modelData.minimized || card.modelData.special
          text: card.modelData.minimized
            ? (strings ? strings.t("minimized") : "Minimized")
            : (strings ? strings.t("dropdown").arg(String(card.modelData.specialName)) : String(card.modelData.specialName))
          color: Util.alpha(Commons.Color.menu.text, 0.72)
          font.family: Style.font.family
          font.pixelSize: Math.max(10, Style.font.caption)
        }
      }

      // Top-left badge (workspace / minimized / dropdown)
      Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: Style.space(6)
        radius: Math.max(2, Style.cornerRadius - 5)
        color: Util.alpha(Commons.Color.background, 0.82)
        border.width: 1
        border.color: Util.alpha((card.modelData.minimized || card.modelData.special || card.modelData.pinned) ? Commons.Color.accent : Commons.Color.menu.border, 0.5)
        implicitWidth: badgeText.implicitWidth + Style.space(10)
        implicitHeight: badgeText.implicitHeight + Style.space(4)

        Text {
          id: badgeText
          anchors.centerIn: parent
          textFormat: Text.PlainText
          text: card.modelData.minimized
            ? (strings ? strings.t("minimized") : "Minimized")
            : (card.modelData.special
              ? (strings ? strings.t("dropdown").arg(String(card.modelData.specialName)) : String(card.modelData.specialName))
              : (strings ? strings.t("workspace").arg(String(card.modelData.workspaceId)) : String(card.modelData.workspaceId)))
          color: Commons.Color.menu.text
          font.family: Style.font.family
          font.pixelSize: Math.max(9, Style.font.caption - 1)
        }
      }

      // Top-right action buttons: Pin (▲) and Close (×)
      Row {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: Style.space(6)
        spacing: Style.space(4)

        Rectangle {
          width: Style.space(22)
          height: Style.space(22)
          radius: width / 2
          opacity: card.modelData.pinned ? 1 : (card.cardHovered ? 0.92 : 0.4)
          color: pinMouse.containsMouse
            ? Util.alpha(Commons.Color.menu.text, 0.24)
            : Util.alpha(Commons.Color.background, 0.78)
          Behavior on opacity { NumberAnimation { duration: Style.duration(100) } }

          Text {
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: "▲"
            color: card.modelData.pinned ? Commons.Color.accent : Commons.Color.menu.text
            font.family: Style.font.family
            font.pixelSize: Style.space(10)
          }

          MouseArea {
            id: pinMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: function(event) {
              event.accepted = true
              overviewRoot.pinEntry(card.modelData)
            }
          }
        }

        Rectangle {
          width: Style.space(22)
          height: Style.space(22)
          radius: width / 2
          opacity: card.cardHovered ? 0.95 : 0.4
          color: closeMouse.containsMouse
            ? Util.alpha(Commons.Color.urgent || "#e05a5a", 0.9)
            : Util.alpha(Commons.Color.background, 0.78)
          Behavior on opacity { NumberAnimation { duration: Style.duration(100) } }

          Text {
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: "×"
            color: Commons.Color.menu.text
            font.family: Style.font.family
            font.pixelSize: Style.space(14)
          }

          MouseArea {
            id: closeMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: function(event) {
              event.accepted = true
              overviewRoot.closeEntry(card.modelData)
            }
          }
        }
      }
    }

    // Footer: app icon + title
    Row {
      width: parent.width
      height: Style.space(24)
      spacing: Style.space(8)

      Image {
        width: Style.space(18)
        height: Style.space(18)
        anchors.verticalCenter: parent.verticalCenter
        source: card.modelData.iconSource || ""
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        smooth: true
        mipmap: true
      }

      Text {
        width: parent.width - Style.space(26)
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: overviewRoot.displayNameFor(card.modelData)
        elide: Text.ElideRight
        color: Commons.Color.menu.text
        font.family: Style.font.family
        font.pixelSize: Style.font.body
        font.bold: card.selected
      }
    }
  }
}
