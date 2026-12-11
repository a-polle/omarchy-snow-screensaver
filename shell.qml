// Omarchy snow screensaver, in the character-cell style of Omarchy's own screensaver:
// the white block logo on black, snow drifting down, then the logo dissolves into snow.
// FALL_THEME=sakura swaps the snow for pink cherry-blossom petals.
// Runs as its own Quickshell config: qs -p ~/.local/share/omarchy-snow-screensaver/shell.qml
// Any key, click, scroll or real mouse movement quits it.
//
// Kept light: no per-frame drawing. Logo cells are plain rectangles that change
// only at their moments; flakes are a small pool of text items moved cell by cell,
// and the GPU just composites them. Back flakes sit behind the opaque logo.

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
  id: root

  readonly property int columns: 90          // grid width, like the stock screensaver
  readonly property int frameMs: 80          // ~12 fps
  readonly property real cycle: 6.0          // one loop: assemble, hold, blow away
  readonly property real revealEnd: 2.0
  readonly property real blushTime: 0.45     // cells show the blush colour this long, then white
  readonly property real blowStart: 4.6
  // Look: "snow" (default) or "sakura". FALL_THEME=sakura in the environment overrides it.
  readonly property string theme: Quickshell.env("FALL_THEME") || "snow"
  readonly property var themes: ({
    snow:   { colors: ["#ffffff", "#f6f6f6", "#ebebeb", "#dedede"], blush: "#ffffff",
              glyphs: ["*", "·", ".", "+"], bloomChar: "*", bloom: 0.35, speed: 0.62, spin: 0.0, drift: 1.4, density: 1.5 },
    sakura: { colors: ["#ffd6e0", "#ffc2d1", "#ffb3c6", "#ff9ebb", "#f48fb1", "#ec7aa0"], blush: "#ffb7c5",
              glyphs: ["'", "`", ",", "."], bloomChar: "*", bloom: 0.3, speed: 1.0, spin: 1.0, drift: 1.0, density: 1.0 }
  })
  readonly property var look: themes[theme] || themes.snow
  readonly property var petalColors: look.colors
  // Logo colours: whites with slight per-cell variation (pink petals pile up on it).
  readonly property var woods: ["#e4e4e4", "#efefef", "#fafafa"]
  readonly property string blush: look.blush
  readonly property bool pileUp: false      // petals resting on the letters (off: plain fall)
  readonly property var tumble: look.glyphs

  FileView { id: brandFile; path: Quickshell.env("HOME") + "/.config/omarchy/branding/screensaver.txt"; blockLoading: true; printErrors: false }
  FileView { id: stockFile; path: "/usr/share/omarchy/logo.txt"; blockLoading: true; printErrors: false }
  readonly property var logoLines: {
    var t = brandFile.text()
    if (!t || !t.trim()) t = stockFile.text()
    return (t || "OMARCHY").replace(/\s+$/, "").split("\n")
  }

  // Ignore input briefly so the screensaver's own appearance doesn't dismiss it.
  // SNOW_TEST=1 (measurements only): ignore input and leave the keyboard alone.
  readonly property bool testMode: Quickshell.env("SNOW_TEST") === "1"
  property bool armed: false
  Timer { interval: 1500; running: !root.testMode; onTriggered: root.armed = true }
  function dismiss() { if (root.armed) Qt.quit() }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: win
      required property var modelData
      screen: modelData
      anchors { top: true; bottom: true; left: true; right: true }
      color: "black"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.namespace: "omarchy-screensaver-snow"
      WlrLayershell.keyboardFocus: root.testMode ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive

      Item {
        id: stage
        anchors.fill: parent
        focus: true
        Keys.onPressed: root.dismiss()

        Rectangle { anchors.fill: parent; color: "black" }

        // Shared state for this screen. Nothing is redrawn per frame: logo cells are
        // rectangles whose visibility/colour change only at their moments, and petals
        // are pooled text items that move cell by cell.
        QtObject {
          id: st
          property real fontPx: Math.max(10, Math.floor(stage.width / root.columns / 0.6))
          property real cellW: fontPx * 0.6
          property real cellH: Math.round(fontPx * 1.32)
          property int cols: Math.max(1, Math.floor(stage.width / cellW))
          property int rows: Math.max(1, Math.floor(stage.height / cellH))
          property var cells: []     // {x, y, ch, w, at, go}
          property var petals: []
          property var freeSlots: []
          property real t: 0
          property real spawnDebt: 0
          property var byAt: []
          property var byWhite: []
          property var byGo: []
          property int iAt: 0
          property int logoWidth: 1
          property var solid: ({})   // grid key -> true where a logo cell is showing
          property var pile: ({})    // grid key -> petal resting there
          property int iWhite: 0
          property int iGo: 0

          function build() {
            var lines = root.logoLines, w = 0
            for (var i = 0; i < lines.length; i++) w = Math.max(w, lines[i].length)
            logoWidth = w
            var ox = Math.floor((cols - w) / 2), oy = Math.floor((rows - lines.length) / 2)
            var out = []
            for (var r = 0; r < lines.length; r++)
              for (var c = 0; c < lines[r].length; c++)
                if (lines[r][c] !== " ")
                  out.push({ x: ox + c, y: oy + r, ch: lines[r][c], w: grain(c, r), i: out.length })
            cells = out
            for (var k = 0; k < petals.length; k++) freePetal(petals[k])
            petals = []
            freeSlots = []
            for (var s2 = 0; s2 < petalPool.count; s2++) freeSlots.push(s2)
            newCycle()
          }

          function grain(c, r) { return Math.floor(Math.random() * root.woods.length) }

          function cellItem(c) { return logoCells.itemAt(c.i) }

          function newCycle() {
            t = 0
            for (var i = 0; i < cells.length; i++) {
              var c = cells[i]
              c.at = Math.random() * root.revealEnd
              c.go = root.blowStart + Math.random() * (root.cycle - root.blowStart - 0.3)
              var it = cellItem(c)
              if (it) it.visible = false
            }
            solid = ({})
            pile = ({})
            byAt = cells.slice().sort(function(a, b) { return a.at - b.at })
            byWhite = byAt
            byGo = cells.slice().sort(function(a, b) { return a.go - b.go })
            iAt = 0; iWhite = 0; iGo = 0
            // A fresh flurry over the upper screen, so petals reach the letters
            // and pile up during the hold.
            var logoTop = Math.floor((rows - root.logoLines.length) / 2)
            for (var f = 0; f < (root.pileUp ? Math.round(cols * 0.6) : 0); f++)
              addPetal({ x0: Math.random() * (cols + 10) - 8, y: Math.random() * logoTop - logoTop * 0.6,
                         vy: (2.2 + Math.random() * 2.4) * root.look.speed, amp: (0.6 + Math.random() * 1.8) * root.look.drift, ph: Math.random() * 6.28,
                         fr: 0.5 + Math.random() * 0.9, wind: 0.3 + Math.random() * 0.5, spin: 2 + Math.random() * 4,
                         bloom: Math.random() < root.look.bloom, front: true })
          }

          function freePetal(p) {
            var it = petalPool.itemAt(p.slot)
            if (it) it.visible = false
            freeSlots.push(p.slot)
          }

          function addPetal(p) {
            if (!freeSlots.length) return
            p.slot = freeSlots.pop()
            p.age = 0
            p.cx = -999; p.cy = -999; p.glyph = ""
            var it = petalPool.itemAt(p.slot)
            it.color = root.petalColors[Math.floor(Math.random() * root.petalColors.length)]
            it.opacity = p.front ? 1.0 : 0.6
            it.z = p.front ? 2 : 0
            petals.push(p)
          }

          function step(dt) {
            t += dt
            if (t >= root.cycle) newCycle()
            var it
            // Logo cells: appear pink, settle white, blow away as petals.
            while (iAt < byAt.length && byAt[iAt].at <= t) {
              it = cellItem(byAt[iAt]); if (it) { it.color = root.blush; it.visible = true }
              solid[byAt[iAt].y * cols + byAt[iAt].x] = true
              iAt++
            }
            while (iWhite < byWhite.length && byWhite[iWhite].at + root.blushTime <= t) {
              it = cellItem(byWhite[iWhite]); if (it) it.color = root.woods[byWhite[iWhite].w]
              iWhite++
            }
            while (iGo < byGo.length && byGo[iGo].go <= t) {
              var C = byGo[iGo++]
              it = cellItem(C); if (it) it.visible = false
              delete solid[C.y * cols + C.x]
              if (Math.random() < 0.55)
                addPetal({ x0: C.x, y: C.y, vy: (2.5 + Math.random() * 3) * root.look.speed, amp: (0.6 + Math.random() * 1.6) * root.look.drift,
                           ph: 0, fr: 0.6 + Math.random() * 0.9, wind: 2.5 + Math.random() * 4,
                           spin: 3 + Math.random() * 4, bloom: Math.random() < root.look.bloom, front: true })
            }
            // New petals from above.
            // Heavier fall early in the loop so the piles build before the blow-away.
            spawnDebt += dt * cols * (root.pileUp && t < root.blowStart - 1.0 ? 0.13 : 0.085) * (root.look.density || 1)
            while (spawnDebt >= 1) {
              spawnDebt -= 1
              var front = Math.random() < (root.pileUp ? 0.6 : 0.45)
              addPetal({ x0: Math.random() * (cols + 20) - 10, y: -1 - Math.random() * 3,
                         vy: (front ? 2.6 + Math.random() * 2.2 : 1.4 + Math.random() * 1.4) * root.look.speed,
                         amp: (0.8 + Math.random() * 2.2) * root.look.drift, ph: Math.random() * 6.28, fr: 0.5 + Math.random() * 0.9,
                         wind: 0.25 + Math.random() * 0.5, spin: 2 + Math.random() * 4,
                         bloom: Math.random() < root.look.bloom, front: front })
            }
            // Move petals; touch an item only when its cell or glyph changes.
            // Front petals that land on a letter (or on other resting petals, or the
            // bottom edge) stay there and pile up until the blow-away lifts them.
            var blowing = t >= root.blowStart
            var keep = []
            for (var i = 0; i < petals.length; i++) {
              var p = petals[i]
              p.age += dt
              if (p.rest) {
                if (!blowing || t < p.liftAt) { keep.push(p); continue }
                // Lift off with the wind.
                delete pile[p.key]
                p.rest = false
                p.x0 = p.cx; p.y = p.cy; p.age = 0; p.ph = 0
                p.vy = 1.5 + Math.random() * 2.5; p.wind = 3 + Math.random() * 4; p.amp = 0.5 + Math.random()
              }
              p.y += p.vy * dt
              if (p.y >= rows + 1) { freePetal(p); continue }
              keep.push(p)
              var cx = Math.round(p.x0 + p.amp * Math.sin(p.ph + p.fr * p.age) + p.wind * p.age)
              var cy = Math.round(p.y)
              if (p.g0 === undefined) p.g0 = Math.floor(Math.random() * root.tumble.length)
              var g = p.bloom ? root.look.bloomChar
                    : root.tumble[(p.g0 + Math.floor(p.age * p.spin * root.look.spin)) % root.tumble.length]
              if (root.pileUp && p.front && !blowing && cx >= 0 && cx < cols && cy >= 0 && cy < rows) {
                var key = cy * cols + cx, below = key + cols
                if (!solid[key] && !pile[key] && (cy === rows - 1 || solid[below] || pile[below]) && Math.random() < 0.9) {
                  p.rest = true; p.key = key
                  p.liftAt = root.blowStart + Math.random() * (root.cycle - root.blowStart - 0.4)
                  pile[key] = p
                  g = "▄"   // a resting petal: a pink half-block on the letter below
                }
              }
              if (cx === p.cx && cy === p.cy && g === p.glyph) continue
              it = petalPool.itemAt(p.slot)
              if (cx !== p.cx || cy !== p.cy) {
                it.x = cx * cellW; it.y = cy * cellH
                it.visible = cx >= 0 && cx < cols && cy >= 0 && cy < rows
                p.cx = cx; p.cy = cy
              }
              if (g !== p.glyph) { it.text = g; p.glyph = g }
            }
            petals = keep
          }
        }

        Repeater {
          id: logoCells
          model: st.cells.length
          Rectangle {
            required property int index
            readonly property var cell: st.cells[index]
            z: 1
            visible: false
            antialiasing: false
            x: cell.x * st.cellW
            y: cell.y * st.cellH + (cell.ch === "▄" ? st.cellH / 2 : 0)
            width: st.cellW + 0.5
            height: cell.ch === "▀" || cell.ch === "▄" ? st.cellH / 2 + 0.5 : st.cellH + 0.5
          }
        }

        Repeater {
          id: petalPool
          model: 380
          Text {
            visible: false
            width: st.cellW
            height: st.cellH
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: st.fontPx
            font.bold: true
            renderType: Text.QtRendering
          }
        }

        Timer {
          id: boot
          interval: 50
          running: true
          onTriggered: st.build()
        }
        onWidthChanged: if (!boot.running) st.build()
        onHeightChanged: if (!boot.running) st.build()

        Timer {
          interval: root.frameMs
          running: true
          repeat: true
          onTriggered: st.step(root.frameMs / 1000)
        }

        MouseArea {
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.BlankCursor
          property real lastX: -1
          property real lastY: -1
          onPositionChanged: function(m) {
            if (lastX >= 0 && Math.abs(m.x - lastX) + Math.abs(m.y - lastY) > 4) root.dismiss()
            lastX = m.x; lastY = m.y
          }
          onPressed: root.dismiss()
          onWheel: root.dismiss()
        }
      }
    }
  }
}
