import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// One animated icon per AI agent that is currently working. Agents drop a flag
// file in /run/user/UID/agent-working/ (see ~/.local/bin/agent-activity); a
// flag older than 180s is treated as stale and removed.
BarWidget {
  id: root
  moduleName: "agent-activity.bar"

  property var active: []
  readonly property int size: Style.bar.statusSlot
  // Light foreground means a dark theme, so marks use their light variant.
  readonly property color fg: bar ? bar.foreground : Commons.Color.foreground
  readonly property bool darkTheme: fg.hslLightness > 0.5
  readonly property bool animate: Style.duration(1) > 0
  // With nothing running, rest as one dim Claude mark so the widget stays put.
  readonly property var shown: active.length > 0 ? active : ["claude"]
  readonly property bool idle: active.length === 0

  // dk / lt: icon file suffix on a dark / light bar (<id>.svg is white, <id>-light.svg is dark).
  // spin / pulse / blink: how its icon moves while working.
  readonly property var agents: ({
    claude:   { dk: "", lt: "-light", spin: true,  pulse: true,  blink: false },
    opencode: { dk: "", lt: "-light", spin: false, pulse: false, blink: true  },
    codex:    { dk: "", lt: "-light",  spin: false, pulse: true,  blink: false },
    cursor:   { dk: "", lt: "-light",  spin: false, pulse: false, blink: true  },
    copilot:  { dk: "", lt: "-light",  spin: true,  pulse: false, blink: false },
    qwen:     { dk: "", lt: "-light", spin: false, pulse: true,  blink: false },
    devin:    { dk: "", lt: "-light",  spin: true,  pulse: false, blink: false },
    kimi:     { dk: "", lt: "-light",  spin: false, pulse: false, blink: true  },
    pi:       { dk: "", lt: "-light", spin: false, pulse: true,  blink: false },
    grok:     { dk: "", lt: "-light",  spin: false, pulse: true,  blink: false }
  })

  implicitWidth: row.implicitWidth + 6
  implicitHeight: size

  Process {
    id: check
    command: ["bash", "-c",
      "d=/run/user/$(id -u)/agent-working; now=$(date +%s); " +
      "for f in \"$d\"/*; do [ -e \"$f\" ] || continue; " +
      "if [ $(( now - $(stat -c %Y \"$f\") )) -lt 180 ]; then basename \"$f\"; else rm -f \"$f\"; fi; done"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var names = String(text || "").split("\n").map(function(s) { return s.trim() })
          .filter(function(s) { return s !== "" && root.agents[s] !== undefined }).sort()
        if (JSON.stringify(names) !== JSON.stringify(root.active)) root.active = names
      }
    }
  }
  Timer {
    interval: 500; running: true; repeat: true; triggeredOnStart: true
    onTriggered: if (!check.running) check.running = true
  }

  Row {
    id: row
    anchors.centerIn: parent
    spacing: 2

    Repeater {
      model: root.shown

      delegate: Item {
        id: cell
        required property string modelData
        readonly property var cfg: root.agents[modelData]
        width: root.size
        height: root.size

        Item {
          id: holder
          anchors.fill: parent
          property real blink: 1
          opacity: blink

          Image {
            id: icon
            anchors.centerIn: parent
            width: root.size - 4
            height: width
            fillMode: Image.PreserveAspectFit
            source: Qt.resolvedUrl("icons/" + cell.modelData +
              (root.darkTheme ? cell.cfg.dk : cell.cfg.lt) + ".svg")
            sourceSize: Qt.size(64, 64)
            smooth: true
            opacity: root.idle ? 0.55 : 1
            Behavior on opacity { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }

            // Slow constant spin (linear is right for constant motion).
            RotationAnimator on rotation {
              from: 0; to: 360; duration: 3000
              loops: Animation.Infinite
              running: root.animate && !root.idle && cell.cfg.spin
              onRunningChanged: if (!running) icon.rotation = 0
            }

            SequentialAnimation on scale {
              running: root.animate && !root.idle && cell.cfg.pulse
              onRunningChanged: if (!running) icon.scale = 1
              loops: Animation.Infinite
              NumberAnimation { to: 1.12; duration: 700; easing.type: Easing.InOutSine }
              NumberAnimation { to: 0.92; duration: 700; easing.type: Easing.InOutSine }
            }
          }

          // Soft blink, on the wrapper so it does not fight the icon's own opacity.
          SequentialAnimation {
            running: root.animate && !root.idle && cell.cfg.blink
            onRunningChanged: if (!running) holder.blink = 1
            loops: Animation.Infinite
            NumberAnimation { target: holder; property: "blink"; to: 0.2; duration: 550; easing.type: Easing.InOutSine }
            NumberAnimation { target: holder; property: "blink"; to: 1.0; duration: 550; easing.type: Easing.InOutSine }
          }
        }
      }
    }
  }
}
