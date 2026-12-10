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
| 2026-12-09 | ~~No save during a life cycle.~~ Resolved in M003: the homestead, including the current egg or creature, is saved. | M002 scope (saving not requested) |
| 2026-12-09 | M002 audio is again Python-synthesised placeholder sound (`tools/generate_audio_m002.py`); ElevenLabs had no credits. Two Suno "Farewell Balloon" tracks exist in the user's Suno library and could be dropped in as `custom/audio/farewell_music.ogg`. | M002 audio |
| 2026-12-09 | Needs pacing was tuned only against the bot (hunger 420 s, thirst 400 s, one watering per bed); real players may find the creature too needy or too easy — tune after playtesting. | M002 balance |
| 2026-12-09 | Creature pathfinding is a simple grid A* with direct steering; at full size the creature can clip through small props (it is kinematic and pushes nothing but knockables). | M002 creatures |
| 2026-12-09 | Ideas noticed (not approved): several creatures at once, naming the creature, photo mode at the farewell, gamepad support, a real music score per life stage. | Ideas only |
| 2026-12-09 | A long Snootle sticks out of the balloon basket (the basket is sized by radius, not length). Reads as funny, but could be revisited. | M002 farewell |
| 2026-12-09 | The M003 brief was cut off mid-sentence ("Where actual …"). It was read as "where actual LAN hardware isn't available, simulate it with local instances". LAN was validated only with two or three game instances on one machine (loopback), not across two physical computers, a real router or Windows Firewall prompts. | M003 delivery |
| 2026-12-09 | M003 sounds (weather loops, toys, purchase, upgrade, page turn, mischief, learned) are again Python-synthesised placeholders (`tools/generate_audio_m003.py`): the connected ElevenLabs key's quota is used up. | M003 audio |
| 2026-12-09 | The lifecycle bot (one bot doing chores one after another at 3× speed) can't keep up with an adult creature's needs: hunger and cleanliness sit near zero late in the cycle, though the cycle still completes. Two real players at 1× should cope, but needs pacing for a solo player with an adult deserves attention in playtesting. | M003 balance |
| 2026-12-09 | Pre-existing since M002: the egg's species (and the dev panel's "next species") was ignored at hatch, and a random species was rolled instead. Fixed in M003 because the egg cart's species-named eggs depend on it. | M003 egg cart |
| 2026-12-09 | Creature personality facets are re-derived from the creature's seed on load, not saved; changing the facet formulas later would change existing saved creatures' personalities (discovered quirks are saved as text, so the scrapbook stays correct). | M003 persistence |
| 2026-12-09 | In the "happy" pose, the Snootle's brows float slightly above its head (its head bobs forward). Minor. | M003 expressions |
| 2026-12-09 | Ideas noticed (not approved): seasons that bias the weather, a photo from the farewell for the scrapbook page, a host-side "kick guest" button, LAN chat emotes. | Ideas only |
| 2026-12-10 | M004 sounds (place ambiences, accents, discovery and rare-find jingles, errand, reunion and breeding jingles, glowing-egg hum and chime, villager murmur, critters) are Python-synthesised placeholders (`tools/generate_audio_m004.py`). Better recorded or designed sounds can be dropped into `custom/audio/`. | M004 audio |
| 2026-12-10 | Co-op expeditions were validated only with local instances on loopback (LAN bots), not on two physical computers. A guest who drops out mid-trip rejoins into the host's current state; this was not tested separately. | M004 LAN |
| 2026-12-10 | Wild creatures and the companion steer directly, without pathfinding, and stay near their home spot. In dense spots they can brush through bushes or small props. | M004 wildlife |
| 2026-12-10 | Pre-existing since M002: the stage-up toast reads "Toffee grew into a fully grown!" for the last stage (the stage name is inserted as a noun). Not changed, because it is outside M004's scope. | M002 text |
| 2026-12-10 | The destination balloon (sized like the farewell balloon) is large next to the landing pad and fills a top-down view. It fades when it hides a gardener, but a smaller expedition balloon might read better. | M004 visuals |
| 2026-12-10 | Destinations are built procedurally when you arrive (about 1–2 s behind the travel curtain on the software renderer). The time on real Windows hardware, and the frame rate in each place on Low, are unverified. | M004 performance |
| 2026-12-10 | Ideas noticed (not approved): more hybrid pairings or a fourth wild species, seasonal or night-time visits, a photo mode for finds, villagers visiting the homestead, the companion fetching finds, a trading post for duplicate items. | Ideas only |
