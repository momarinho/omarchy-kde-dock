import QtQuick
import qs.Commons

Item {
  id: appIcon

  property int iconSize: 36
  property url source

  function reveal() {
    if (current.status !== Image.Loading && previous.source.toString() !== "") fadeIn.restart()
  }

  onSourceChanged: {
    fadeIn.stop()
    // Set while the current image still holds it, so it comes from the
    // cache. One still loading leaves the icon on screen where it is.
    if (current.status === Image.Ready) previous.source = current.source
    current.opacity = previous.source.toString() !== "" ? 0 : 1
    current.source = appIcon.source
    appIcon.reveal()
  }
  Component.onCompleted: current.source = appIcon.source

  Image {
    id: previous
    anchors.fill: parent
    sourceSize: current.sourceSize
    fillMode: Image.PreserveAspectFit
    asynchronous: true
    smooth: true
    mipmap: true
  }

  Image {
    id: current
    anchors.fill: parent
    sourceSize: Qt.size(appIcon.iconSize * 2, appIcon.iconSize * 2)
    fillMode: Image.PreserveAspectFit
    asynchronous: true
    smooth: true
    mipmap: true
    onStatusChanged: appIcon.reveal()
  }

  NumberAnimation {
    id: fadeIn
    target: current
    property: "opacity"
    to: 1
    duration: Style.duration(250)
    easing.type: Easing.OutCubic
    onFinished: previous.source = ""
  }
}
