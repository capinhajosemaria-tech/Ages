---
name: godot-shaders
description: Write or fix a .gdshader of STRATA. Use for a SHADER ERROR, a new effect, shader parameters set from GDScript, or something that looks washed out, glows at night, sorts wrong or casts no shadow.
---
Adapted from `godot-shaders` in awesome-gamedev-agent-skills (Apache-2.0, see `../SOURCES.md`); shortened and fitted to STRATA.

## Before writing
- Look for the effect first: shaders live in `game/nature/`, `game/battle/`, `game/ui/`. What several share is in `air.gdshaderinc` (sun, sky, mist, fog of the unknown), `painted.gdshaderinc` and `man.gdshaderinc` (limbs).
- STRATA is **Forward+ only**. Judge the look with Vulkan (`tools/look_shot.gd`, `tools/battle_look.gd`; CLAUDE.md says how), never with `opengl3`.

## Rules of this game
- **Lit, not painted.** Never multiply by the colour of the sun yourself: the thing would glow at night. Photograph it at noon, dusk and night (`name@hour`).
- Anything heavy asks `Graphics.of("…")` in `apply_quality()` and joins with `Graphics.follow(self)`.
- No shadows on fire lights.
- `uniform vec2 pts[N]` from GDScript did not reach the shader; `const vec2[]` does.

## Godot 4 facts that bite
- `spatial` writes `ALBEDO`, `EMISSION`, `ROUGHNESS`; `COLOR` is the read-only vertex colour there. `canvas_item` writes `COLOR`.
- A colour uniform or colour texture needs `: source_color`, or it looks washed out or dark. Data (normals, masks) must not have it.
- Any mention of `ALPHA` in a `spatial` shader moves the whole material to the transparent pass: wrong order, no shadow, no SSAO. For cut-outs (leaves) set `ALPHA_SCISSOR_THRESHOLD` as well.
- The screen and the depth: `uniform sampler2D s : hint_screen_texture;` / `hint_depth_texture`, read with `SCREEN_UV`. `SCREEN_TEXTURE` no longer exists.
- `MODEL_MATRIX * vec4(VERTEX, 1.0)` in `vertex()` gives the world position; pass it on with a `varying`.
- `TIME` jumps back to zero every hour: use periods that divide 3600, or a time of your own.
- Outside 0..1 a texture is clamped unless the sampler has `repeat_enable`.
- Cost: texture reads and `discard` first, then overdraw of large see-through pieces. Work out in `vertex()` what is linear across a triangle; prefer `mix`, `step`, `smoothstep` to a per-pixel `if`.

## Check
1. `ONLY=test_shaders sh tools/check_godot.sh` compiles every shader in seconds, without a graphics card. `load()` alone does not compile one. The mistake is printed as `SHADER ERROR` with its line.
2. Photograph it with Vulkan, before and after, at the same view and hour. Headless says nothing about how it looks.
3. If it is drawn often, measure with `tools/quality_shot.gd` (skill `performance`).
