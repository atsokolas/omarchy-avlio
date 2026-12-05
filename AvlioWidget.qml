import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "avlio.launcher"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight
  readonly property string pinnedWorld: settings && typeof settings.pinnedWorld === "string"
    ? settings.pinnedWorld : ""

  property string attentionTarget: ""
  property double attentionAt: 0
  property double now: Date.now()
  readonly property bool needsAttention: attentionTarget !== "" &&
    attentionAt <= now && now - attentionAt < 2400000

  function readAttention(raw) {
    try {
      const status = JSON.parse(raw)
      attentionTarget = typeof status.target === "string" ? status.target : ""
      attentionAt = typeof status.at === "number" ? status.at : 0
      now = Date.now()
    } catch (_) {
      attentionTarget = ""
      attentionAt = 0
    }
  }

  FileView {
    id: attentionFile
    readonly property string runtime: Quickshell.env("XDG_RUNTIME_DIR")
    path: runtime ? runtime + "/avlio-attention.json" : ""
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
    onLoaded: root.readAttention(text())
    onLoadFailed: root.readAttention("")
  }

  Timer {
    interval: 15000
    running: true
    repeat: true
    onTriggered: {
      root.now = Date.now()
      if (!root.needsAttention) attentionFile.reload()
    }
  }

  // The plugin's own launcher, so the bar works before bin/avlio-setup puts it on PATH.
  readonly property string avlio: decodeURIComponent(String(Qt.resolvedUrl("bin/avlio")).replace(/^file:\/\//, ""))

  function launch(section, appId) {
    popup.close()
    Quickshell.execDetached(appId ? [root.avlio, section, appId] : [root.avlio, section])
  }

  Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: (root.vertical ? "A" : "Avlio") + (root.needsAttention ? " ·" : "")
    active: root.needsAttention
    tooltipText: strings.t(root.needsAttention ? "attention" : "tooltip")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) popup.open = !popup.open
      else root.launch(mouseButton === Qt.MiddleButton ? "aura" : root.needsAttention ? "attention" : "wall", "")
    }
  }

  PopupCard {
    id: popup
    anchorItem: button
    bar: root.bar
    contentWidth: fittedContentWidth(Style.space(220))
    contentHeight: fittedContentHeight(actions.implicitHeight)

    Column {
      id: actions
      anchors.fill: parent
      spacing: Style.space(4)

      Repeater {
        model: [
          { label: strings.t("wall"), route: "wall" },
          { label: strings.t("aura"), route: "aura" },
          { label: strings.t("morning"), route: "morning" },
          { label: strings.t("inbox"), route: "inbox" },
          { label: strings.t("agents"), route: "agents" },
          { label: strings.t("notifications"), route: "notifications" },
          { label: strings.t("quattro"), route: "quattro" },
          { label: strings.t("world"), route: "world" }
        ]

        delegate: WidgetButton {
          required property var modelData
          width: actions.width
          bar: root.bar
          text: modelData.label
          visible: {
            if (modelData.route === "morning") return root.setting("morningDesk", false) === true
            if (modelData.route === "world") return /^[a-z0-9][a-z0-9-]{0,127}$/.test(root.pinnedWorld)
            return true
          }
          onPressed: function(mouseButton) {
            if (mouseButton === Qt.LeftButton)
              root.launch(modelData.route, modelData.route === "world" ? root.pinnedWorld : "")
          }
        }
      }
    }
  }
}
