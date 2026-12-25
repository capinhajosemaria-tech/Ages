---
name: game-ui
description: Build or review a screen, sheet, bar or card of STRATA. Use for new interface, text that is cut or covered, dead clicks, keyboard and Esc, or a check of readability.
---
Ideas from `game-ui-ux` in awesome-gamedev-agent-skills (Apache-2.0, see `../SOURCES.md`), rewritten for STRATA (PC, mouse and keyboard, English text).

## Use what exists
`HudTheme.make()` (parchment), `night()` (over a painting), `primary()` (the one stone plaque of a screen); `HudArt` for painted parts and fonts; `CitySheet` for every sheet of the village; `Motion` for movement; `Flow.go` to change scene and `Flow.escape` for Esc. A new key also goes into `ControlsScreen`.

## Rules
- **Containers and anchors**, no fixed `(x, y)`. The base is 1920×1080 with `canvas_items` + `expand`: corners are anchored to their corner, so ultrawide shows more world and nothing floats.
- **One main action** per screen. A button that can't be pressed says why, next to it.
- **Readable**: 18 px or more at 1080p, text on its background 4.5:1 or more. Never colour alone (the two armies, warnings): add an icon, a shape or a word.
- **Events, not polling**: fill once when opened, then change when the thing changes. No text rebuilt every frame.
- **On top means on top**: an open sheet takes the mouse; what is below gets neither click nor key. Esc closes the topmost thing only, and what was below works again.
- **Clicks on the world** must not go through the interface, and see-through decoration must not eat them (`mouse_filter = IGNORE`).
- Text sizes itself: try the longest name, a five-digit number and the largest interface size in Settings.
- What the player must decide on is near where they are looking; what is merely nice goes to the edges.

## Check
1. A new screen or sheet gets its check in `game/tests/screens/`: open it, press each button, close it with Esc. `ONLY=screens sh tools/check_godot.sh`.
2. Photograph with `tools/ui_shot.gd -- <folder> menus setup` or `tools/village_look.gd` at 1280×720, 1920×1080 and 2560×1080, and with the largest interface size. **Look at the pictures**: covered things, cut words, off-centre icons.
3. Before a large change in the look, show José 1–2 pictures.
