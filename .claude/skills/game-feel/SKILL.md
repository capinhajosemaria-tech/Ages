---
name: game-feel
description: Make an action in STRATA feel good (a blow, a charge, a building finished, a button). Use when something works but feels flat, weightless or unclear, or when adding shake, flashes, dust, sound or movement to an event.
---
Ideas from `game-feel` in awesome-gamedev-agent-skills (Apache-2.0, see `../SOURCES.md`), rewritten for STRATA.

1. **Find the event.** Feedback answers something the rules did (a hit, a gate broken, a house built). `sim/` stays pure: it reports, and the scene (`BattlePuffs`, `Missiles`, `BattleSounds`, `CitySounds`, `Motion`) shows. Feedback never changes a rule, a hit area or a position in the sim.
2. **Give it a size**, so that the whole game keeps its proportions:

| Size | Examples | What it gets |
|---|---|---|
| small | step, hover, a man hit in a crowd | a sound or a small movement, one thing only |
| medium | a charge lands, a house is built, a band is trained | sound, dust or movement |
| large | the gate breaks, the Chieftain falls, victory | sound, particles, a little camera or a pause in the interface |

   With 200 men on the field nearly every blow is small. What happens fifty times a minute must stay quiet, or the great moments are lost.
3. **Add one thing at a time**, sound first (`Sfx.play(event)`, data in `data/common/sfx.json`): it is the cheapest and says the most. Stop when the event reads.
4. **Ease.** Arrive with ease-out, overshoot a little for a pop, ease-in only for a wind-up before a blow. In the interface use `Motion` (`rise`, `pop`, `beat`, `count`…), never a loose tween: it obeys the "Menu animations" setting and the battle's clock.
5. **Everything comes back to rest**: size, colour, camera. Two events 30 ms apart must not leave it bent.

Careful with
- **Freezing time on a hit.** `Engine.time_scale` would stop two hundred men for one blow, and the battle has its own speeds and pause. Hold the pose of the two men instead.
- **Camera shake** in a strategy game: only for large events, small, fading by itself, moving the camera's offset and never the point it looks at. Layered sines, not a new random number each frame, which buzzes. It needs a way to be turned off.
- **Flashes**: never more than three large ones a second.
- **Waiting**: no effect may hold back an order of the player.

Check: `tools/battle_film.gd` (QUALITY=low) for movement, `tools/troop_look.gd` for poses, `tools/sound_check.gd` for loudness, the screens test for the interface. Then José: does the blow read, is anything tiring after ten minutes? Before a large change in the look, show him 1–2 pictures.
