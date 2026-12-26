import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BorderSurface {
  id: headerBar

  property var overviewRoot: null
  property var strings: null

  function focusSearch() {
    searchInput.forceActiveFocus()
  }

  anchors.top: parent.top
  anchors.horizontalCenter: parent.horizontalCenter
  width: Math.min(parent.width, Style.space(980))
  height: headerRow.implicitHeight + padding * 2
  radius: Style.cornerRadius
  color: Util.alpha(Commons.Color.menu.background, 0.92)
  borderSpec: Border.surfaceSpec("menu", "border", Commons.Color.menu.border, Style.normalBorderWidth)
  padding: Style.spacing.sm

  MouseArea {
    anchors.fill: parent
    onClicked: function(event) { event.accepted = true }
  }

  Column {
    id: headerRow
    x: headerBar.contentLeftInset
    y: headerBar.contentTopInset
    width: headerBar.width - headerBar.contentLeftInset - headerBar.contentRightInset
    spacing: Style.spacing.xs

    Row {
      width: parent.width
      spacing: Style.spacing.sm

      // Scope toggle pills
      Row {
        spacing: Style.spacing.xxs

        Rectangle {
          radius: Math.max(4, Style.cornerRadius - 2)
          color: overviewRoot.scope === "current" && overviewRoot.workspaceFilter === -1
            ? Commons.Color.accent
            : Util.alpha(Commons.Color.menu.text, 0.08)
          implicitWidth: scopeCurText.implicitWidth + Style.space(18)
          implicitHeight: Style.space(30)

          Text {
            id: scopeCurText
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: strings.t("scopeCurrent")
            color: overviewRoot.scope === "current" && overviewRoot.workspaceFilter === -1
              ? Commons.Color.background
              : Commons.Color.menu.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            font.bold: overviewRoot.scope === "current" && overviewRoot.workspaceFilter === -1
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              overviewRoot.scope = "current"
              overviewRoot.workspaceFilter = -1
              overviewRoot.selectedIndex = 0
            }
          }
        }

        Rectangle {
          radius: Math.max(4, Style.cornerRadius - 2)
          color: overviewRoot.scope === "all" && overviewRoot.workspaceFilter === -1
            ? Commons.Color.accent
            : Util.alpha(Commons.Color.menu.text, 0.08)
          implicitWidth: scopeAllText.implicitWidth + Style.space(18)
          implicitHeight: Style.space(30)

          Text {
            id: scopeAllText
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: strings.t("scopeAll") + " (" + overviewRoot.allWindows.length + ")"
            color: overviewRoot.scope === "all" && overviewRoot.workspaceFilter === -1
              ? Commons.Color.background
              : Commons.Color.menu.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            font.bold: overviewRoot.scope === "all" && overviewRoot.workspaceFilter === -1
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              overviewRoot.scope = "all"
              overviewRoot.workspaceFilter = -1
              overviewRoot.selectedIndex = 0
            }
          }
        }
      }

      // Instant search box
      Rectangle {
        id: searchBox
        width: Math.max(Style.space(160), parent.width - scopeAllText.implicitWidth - scopeCurText.implicitWidth - hotCornerChip.width - Style.space(66))
        height: Style.space(30)
        radius: Math.max(4, Style.cornerRadius - 2)
        color: Util.alpha(Commons.Color.background, 0.72)
        border.width: 1
        border.color: searchInput.activeFocus
          ? Commons.Color.accent
          : Util.alpha(Commons.Color.menu.border, 0.5)

        Text {
          anchors.left: parent.left
          anchors.leftMargin: Style.spacing.sm
          anchors.verticalCenter: parent.verticalCenter
          visible: overviewRoot.searchQuery.length === 0
          textFormat: Text.PlainText
          text: strings.t("searchPlaceholder")
          color: Util.alpha(Commons.Color.menu.text, 0.45)
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }

        TextInput {
          id: searchInput
          anchors.left: parent.left
          anchors.leftMargin: Style.spacing.sm
          anchors.right: clearSearchBtn.left
          anchors.rightMargin: Style.spacing.xs
          anchors.verticalCenter: parent.verticalCenter
          color: Commons.Color.menu.text
          selectionColor: Util.alpha(Commons.Color.accent, 0.4)
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          clip: true
          text: overviewRoot.searchQuery
          onTextEdited: {
            overviewRoot.searchQuery = text
            overviewRoot.selectedIndex = 0
          }

          Keys.onPressed: function(event) {
            var list = overviewRoot.visibleWindows
            var cols = Math.max(1, overviewRoot.gridMetrics.columns)
            if (event.key === Qt.Key_Escape) {
              event.accepted = true
              if (overviewRoot.searchQuery.length > 0) {
                overviewRoot.searchQuery = ""
              } else {
                overviewRoot.close()
              }
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
              event.accepted = true
              if (list.length > 0) overviewRoot.activateEntry(list[overviewRoot.selectedIndex])
            } else if (event.key === Qt.Key_Tab && list.length > 0) {
              event.accepted = true
              overviewRoot.selectedIndex = (overviewRoot.selectedIndex + 1) % list.length
            } else if (event.key === Qt.Key_Backtab && list.length > 0) {
              event.accepted = true
              overviewRoot.selectedIndex = (overviewRoot.selectedIndex - 1 + list.length) % list.length
            } else if (event.key === Qt.Key_Right && overviewRoot.searchQuery.length === 0 && list.length > 0) {
              event.accepted = true
              overviewRoot.selectedIndex = (overviewRoot.selectedIndex + 1) % list.length
            } else if (event.key === Qt.Key_Left && overviewRoot.searchQuery.length === 0 && list.length > 0) {
              event.accepted = true
              overviewRoot.selectedIndex = (overviewRoot.selectedIndex - 1 + list.length) % list.length
            } else if (event.key === Qt.Key_Down && list.length > 0) {
              event.accepted = true
              overviewRoot.selectedIndex = Math.min(list.length - 1, overviewRoot.selectedIndex + cols)
            } else if (event.key === Qt.Key_Up && list.length > 0) {
              event.accepted = true
              overviewRoot.selectedIndex = Math.max(0, overviewRoot.selectedIndex - cols)
            } else if (event.key === Qt.Key_Delete && overviewRoot.searchQuery.length === 0 && list.length > 0) {
              event.accepted = true
              overviewRoot.closeEntry(list[overviewRoot.selectedIndex])
            }
          }
        }

        Rectangle {
          id: clearSearchBtn
          anchors.right: parent.right
          anchors.rightMargin: Style.spacing.xxs
          anchors.verticalCenter: parent.verticalCenter
          width: Style.space(22)
          height: Style.space(22)
          radius: width / 2
          visible: overviewRoot.searchQuery.length > 0
          color: clearMouse.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.16) : "transparent"

          Text {
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: "×"
            color: Commons.Color.menu.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }

          MouseArea {
            id: clearMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              overviewRoot.searchQuery = ""
              searchInput.forceActiveFocus()
            }
          }
        }
      }

      // Hot Corner toggle chip
      Rectangle {
        id: hotCornerChip
        radius: Math.max(4, Style.cornerRadius - 2)
        color: overviewRoot.hotCornerEnabled
          ? Util.alpha(Commons.Color.accent, 0.2)
          : Util.alpha(Commons.Color.menu.text, 0.08)
        border.width: 1
        border.color: overviewRoot.hotCornerEnabled
          ? Commons.Color.accent
          : Util.alpha(Commons.Color.menu.border, 0.4)
        width: hotCornerLabel.implicitWidth + Style.space(18)
        height: Style.space(30)

        Text {
          id: hotCornerLabel
          anchors.centerIn: parent
          textFormat: Text.PlainText
          text: overviewRoot.hotCornerEnabled ? strings.t("hotCornerOn") : strings.t("hotCornerOff")
          color: overviewRoot.hotCornerEnabled ? Commons.Color.accent : Util.alpha(Commons.Color.menu.text, 0.75)
          font.family: Style.font.family
          font.pixelSize: Math.max(10, Style.font.caption)
          font.bold: overviewRoot.hotCornerEnabled
        }

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: overviewRoot.setHotCorner(!overviewRoot.hotCornerEnabled)
        }
      }
    }

    // Workspace filter pills when there are multiple workspaces or minimized windows.
    Flow {
      width: parent.width
      spacing: Style.spacing.xxs
      visible: overviewRoot.tabInfo.workspaces.length > 1 || overviewRoot.tabInfo.hasMinimized

      Repeater {
        model: overviewRoot.tabInfo.workspaces

        delegate: Rectangle {
          required property int modelData
          readonly property bool active: overviewRoot.workspaceFilter === modelData

          radius: Math.max(3, Style.cornerRadius - 3)
          color: active ? Util.alpha(Commons.Color.accent, 0.28) : Util.alpha(Commons.Color.menu.text, 0.07)
          border.width: 1
          border.color: active ? Commons.Color.accent : "transparent"
          implicitWidth: wsPillText.implicitWidth + Style.space(14)
          implicitHeight: Style.space(24)

          Text {
            id: wsPillText
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: strings.t("workspace").arg(String(modelData))
            color: active ? Commons.Color.accent : Commons.Color.menu.text
            font.family: Style.font.family
            font.pixelSize: Math.max(10, Style.font.caption)
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              overviewRoot.scope = "all"
              overviewRoot.workspaceFilter = active ? -1 : modelData
              overviewRoot.selectedIndex = 0
            }
          }
        }
      }

      Rectangle {
        id: minPill
        visible: overviewRoot.tabInfo.hasMinimized
        readonly property bool active: overviewRoot.workspaceFilter === -2

        radius: Math.max(3, Style.cornerRadius - 3)
        color: minPill.active ? Util.alpha(Commons.Color.accent, 0.28) : Util.alpha(Commons.Color.menu.text, 0.07)
        border.width: 1
        border.color: minPill.active ? Commons.Color.accent : "transparent"
        implicitWidth: minPillText.implicitWidth + Style.space(14)
        implicitHeight: Style.space(24)

        Text {
          id: minPillText
          anchors.centerIn: parent
          textFormat: Text.PlainText
          text: strings.t("minimized")
          color: minPill.active ? Commons.Color.accent : Commons.Color.menu.text
          font.family: Style.font.family
          font.pixelSize: Math.max(10, Style.font.caption)
        }

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            overviewRoot.scope = "all"
            overviewRoot.workspaceFilter = minPill.active ? -1 : -2
            overviewRoot.selectedIndex = 0
          }
        }
      }
    }
  }
}
