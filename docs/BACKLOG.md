# Deferred observations — not approved tasks

Record only observations found during approved work. An item here is **not** permission to implement or add to the current objective.

| Date | Observation | Context |
| --- | --- | --- |
| 2026-12-09 | GUT/GdUnit4 could not be downloaded (GitHub blocked in the build environment); a minimal custom runner is used instead. | Pilot 001 tests |
| 2026-12-09 | Audio is placeholder sound synthesised in Python (`tools/generate_audio.py`); the ElevenLabs sound-effect quota was exhausted. Recorded or professionally designed sounds would improve the mood a lot. | Pilot 001 audio |
| 2026-12-09 | Windows build was exported on Linux and not run on Windows; the runtime `custom/` override was not verified against the exported game (pending). The exe has no custom icon or version info (rcedit not available). | Pilot 001 delivery |
| 2026-12-09 | Visuals were checked only with the Mesa lavapipe software renderer; real-GPU performance and look on Windows are unverified. The diorama is built procedurally at start-up (a few seconds). | Pilot 001 rendering |
| 2026-12-09 | Exit logs show "resources still in use" / ObjectDB leak warnings (harmless, shutdown only). | Pilot 001 |
| 2026-12-09 | Possible enhancements noticed: egg reaction to the well water, gardener carrying the bucket, day/night cycle, gamepad support. | Ideas only, not approved |
| 2026-12-09 | Setting MSAA 2× at runtime made the Forward+ tilt-shift DOF blur the whole screen (Mesa lavapipe). MSAA stays at 4× via `project.godot`; root cause not investigated (possibly a Godot DOF/MSAA issue). | M002 graphics profiles |
| 2026-12-09 | No save during a life cycle: quitting loses the current egg/creature (only keeper points, rank and the album persist). | M002 scope (saving not requested) |
| 2026-12-09 | M002 audio is again Python-synthesised placeholder sound (`tools/generate_audio_m002.py`); ElevenLabs had no credits. Two Suno "Farewell Balloon" tracks exist in the user's Suno library and could be dropped in as `custom/audio/farewell_music.ogg`. | M002 audio |
| 2026-12-09 | Needs pacing was tuned only against the bot (hunger 420 s, thirst 400 s, one watering per bed); real players may find the creature too needy or too easy — tune after playtesting. | M002 balance |
| 2026-12-09 | Creature pathfinding is a simple grid A* with direct steering; at full size the creature can clip through small props (it is kinematic and pushes nothing but knockables). | M002 creatures |
| 2026-12-09 | Ideas noticed (not approved): several creatures at once, naming the creature, photo mode at the farewell, gamepad support, a real music score per life stage. | Ideas only |
| 2026-12-09 | A long Snootle sticks out of the balloon basket (the basket is sized by radius, not length). Reads as funny, but could be revisited. | M002 farewell |
