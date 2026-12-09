# EggHouse — Milestone 002 "A Little Life": report

Branch `claude/busy-hamilton-j8vykd`. Built and tested with Godot 4.7.2-stable.

## What you get

- **Windows build:** `EggHouse-M002-windows.zip`. It contains `EggHouse.exe`, three launch scripts, `README.txt` and an empty `custom/` folder.

  | Launcher | Renderer |
  | --- | --- |
  | `EggHouse (High).bat` | Forward+ |
  | `EggHouse (Low).bat` | Compatibility/OpenGL. Never touches the High renderer. |
  | `EggHouse (Low, dev tools).bat` | Low, plus the F3 developer panel |

- **Screenshots:** `screenshots/` (High profile). The bot fall shots were not rendered.

  | File | Shows |
  | --- | --- |
  | `00` | Species sheet: Fluffle, Snootle and Moomph, each in idle, walk, eat, sleep, happy and sad poses |
  | `01–11` | The diorama |
  | `12–13` | Incubation card and cracks |
  | `14–15` | Hatching |
  | `16–17` | Kitchen and bowl |
  | `18–20` | Juvenile, adult and fully grown |
  | `21–22` | The balloon farewell |
  | `23` | Summary |
  | `24` | A new egg by parachute |
  | `25` | Settings |
  | `low_*` | The same game under the Low profile |

- **Design and balancing notes:** `docs/BALANCE.md`. Every value is provisional.
- **Playtest checklist:** prioritised, in `tests/README.md`.

## What changed

1. **Graphics profiles.**
   - High (Forward+) and Low (Compatibility).
   - Esc → Settings explains the running profile and when a restart is needed. "Restart now" relaunches.
   - The choice is stored in `override.cfg` next to the exe.
   - Launch scripts force a profile with `--rendering-method`.
   - A launch guard falls back to Low after a High start that crashed.
   - Low also thins grass and particles and drops SSAO, DOF and soft shadows.
2. **Egg handling.** A velocity controller replaces the impulses: target speed, sideways drift cancelled, quick braking. It is funnelled through station entrances, glances off posts and settles gently into a station.
3. **Falling.** The invisible boundary is gone. Egg and gardener both tumble off with a whistle, then drop back by parachute onto a safe spot. One penalty per incident (−5 for the egg, −2 for the gardener). Progress is kept.
4. **Incubation.** Speed = temperature × nutrition × comfort × care, and it never goes backwards. The HUD egg card shows %, "hatching in about N min" and what is holding it back. You feed the egg by tucking vegetables or meals against it. Life signs escalate to hops and shell cracks.
5. **Hatching.** Shake, burst of shell and confetti, light, fanfare. The creature appears with a shell cap. Species and personality are revealed with a name.
6. **Creatures.**
   - Three original procedural species with their own gait, body plan, voice and appetite.
   - A personality independent of species (playful, lazy, mischievous, timid).
   - Poses: idle, walk, eat, sleep, sit, play, happy, sad, groom, beg; emotes, tears and vocalisations.
   - Six needs, shown on the creature card and through behaviour. Nothing is lethal.
7. **Activities.** All physical, one item in hand, no inventory:
   - Five garden beds: sow, water, fertilise, harvest.
   - Well and bucket, water trough, kitchen hearth (1–2 vegetables → three recipes), bowl.
   - Droppings and scoop, then compost or fertiliser. A potty patch.
   - Nest bedding that gets dirty, refreshed with straw.
   - Brush or bucket wash, a throwable ball, petting.
   - The creature sleeps in the nest on its own; the "Bed" command encourages it.
8. **Learned behaviour.** Seven skills (come, stay, bed, bowl, wait, groom, toilet), separate from the personality.
   - A reward window: pet or treat within 7 s.
   - Routines (bowl, bed, potty, waiting) train too.
   - Commands 1/2/3 (Come, Stay, Bed) with patience: each ignored command makes the next likelier.
   - Weighted, humorous misbehaviour: stealing vegetables, knocking pots over, odd naps (in the trough, on the well…), whining, zoomies, snatching food from your hands, accidents.
9. **Growth.** Hatchling → Juvenile → Adult → Fully grown (0.4 m → 4.9 m). Appetite, stride, footsteps and presence scale with size; above 3.2 m stomps shake the camera. The rate depends on wellbeing. The dev panel can accelerate it.
10. **Release.** Ring the bell twice once fully grown. A striped balloon with a creature-sized basket descends; the creature hops in, looks back, cries and whimpers. The gardener waves, farewell music plays and the balloon drifts away.
11. **Upbringing score.** Six weighted factors minus fall penalties, giving 0–100 and stars. Keeper points and ranks; a Keeper's album in the menu. "Find another mysterious egg" always works.
12. **LAN preparation.**
    - Every interaction, station, fall and command takes the acting player.
    - `homestead.players` and per-player interaction focus.
    - Tested with two gardeners sharing stations.
    - No networking.
13. **UI.** Main menu (Play/Continue, Settings, Controls, Album). Contextual `[E] …` prompts with a highlight ring. A small egg card or creature card. Short contextual tips, a toast queue and a controls sheet (H).
14. **Audio.** 51 new small synthesised sounds:
    - Three voices × six moods.
    - Hatching, garden, water, cooking, eating, grooming, ball, bell.
    - Small and big footsteps.
    - Fall whistle and landing, balloon burner, farewell music.
15. **Dev tools.** The F3 panel can:
    - Set time ×1/5/20/60.
    - Complete incubation and choose the next species.
    - Advance growth or jump to fully grown.
    - Adjust needs and manners.
    - Add 100 points.
    - Start the farewell or a new egg.

## Tests

- **Unit and integration tests:** 43 passed, 0 failed (`godot --headless --path . --script res://tests/run_tests.gd`). New in this milestone:
  - `test_care_models.gd`: 13 tests.
  - `test_care_loop.gd`: 6 tests, including two gardeners.
- **Autoplay bot (pilot regression):** 11 of 11 legs reached.
- **Lifecycle bot** (`-- --lifecycle`, headless, simulation ×3, about 14 min): **28 of 28 checks passed**.

  | Phase | Checks |
  | --- | --- |
  | Falls | Egg and gardener each fall, come back and are penalised once |
  | Egg care | Feeding and greenhouse warming, then incubation, then hatching |
  | Chores | Bowl, trough, cooking, brushing, scooping, bedding, ball and come were all used |
  | Training | At least one reward; learned behaviour improved |
  | Growth | Fully grown |
  | Farewell | Started, then a summary whose score includes the fall penalty |
  | New egg | Arrives and lands safely |

- **Rendered tours:** High (Forward+) and Low (Compatibility) both ran start to finish without script errors.

## Not validated

- **Not run on Windows.** The exe was exported on Linux and never started on Windows. The `.bat` launchers, `override.cfg` writing next to the exe, the launch guard and "Restart now" are therefore untested on Windows. They worked from source on Linux.
- **Software rendering only.** Visuals and performance were checked only with Mesa software rendering (lavapipe/llvmpipe), so frame rates on your laptop and desktop are unknown.
- **No human playtest.** Feel, pacing, how understandable the activities are, and whether the farewell is sad all need you.
- **Audio not heard.** Sounds were synthesised and checked by waveform only.

## Known limitations

- **No mid-cycle save.** Quitting loses the current egg or creature; points, rank and album persist.
- **Placeholder sound.** Sounds are synthesised placeholders. Two Suno "Farewell Balloon" songs are in your Suno library; drop one in as `custom/audio/farewell_music.ogg`. ElevenLabs had no credits.
- **Simple creature pathfinding.** A grid A*; a huge creature can clip small props.
- **MSAA.** Stays at 4× in High: setting 2× at runtime blurred the whole screen through the DOF.
- **Untuned balance.** Values were tuned against the bot, not people.
- **Log noise at exit.** Exit logs show "resources still in use" warnings, as in the pilot. Harmless.
