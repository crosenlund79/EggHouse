# EggHouse — Milestone 002: A Little Life

A cozy little game in Godot 4.7. A ridiculously large, mysterious egg lands in a hand-crafted miniature homestead.

- **Incubate it:** keep it warm, fed and comfortable.
- **Hatch it:** find out what comes out.
- **Raise it:** grow vegetables, cook, carry water, clean up after it, groom it, play ball and teach it manners, while it grows from knee-high to comically huge.
- **Let it go:** when it is fully grown, ring the bell, wave it off in a hot-air balloon and see how well you raised it. Then a new egg arrives.

**Windows build:** `deliverables/milestone-002/EggHouse-M002-windows.zip`. Unzip it, then start one of these:

| Launcher | Renderer |
| --- | --- |
| `EggHouse (High).bat` | Forward+ |
| `EggHouse (Low).bat` | Compatibility/OpenGL. Use this if High crashes. |
| `EggHouse (Low, dev tools).bat` | Low, plus the developer panel (F3) |
| `EggHouse.exe` | Your saved choice from Settings |

**More:**
- **Screenshots:** `deliverables/milestone-002/screenshots/`
- **Design decisions and provisional balancing:** [`docs/BALANCE.md`](docs/BALANCE.md)
- **Pilot 001:** `deliverables/pilot-001/`

![Overview](deliverables/milestone-002/screenshots/01_overview.jpg)

## Run from source

Open the folder in Godot 4.7 and press Play, or run:

```bash
godot --path .
```

For Low graphics:

```bash
godot --path . --rendering-method gl_compatibility
```

For the developer panel, append `-- --dev` to either command. It is always available in debug builds.

## Controls

Everything works keyboard-only. The mouse is optional (drag to orbit, wheel to zoom). Press **H** in game for the overview.

| Action | Keys |
| --- | --- |
| Walk | W A S D / arrow keys |
| Push / roll the egg | Walk into it |
| Use / pick up / give (the highlighted thing) | E / Enter |
| Drop / throw what you carry | Q / Shift |
| Pet the creature / listen to the egg | F / Space |
| Commands: Come / Stay / Bed | 1 / 2 / 3 |
| Call the egg back | R |
| Rotate camera | , and . (or right/middle-drag) |
| Tilt camera | PgUp / PgDn |
| Zoom | Z X / + − (or mouse wheel) |
| Help / hide interface | H (F1) / U |
| Menu (settings, controls, album) | Esc |
| Fullscreen | F11 |
| Developer panel | F3 (with `--dev`) |

## Layout

| Path | Responsibility |
| --- | --- |
| `src/main/` | Assembles the game; input map; input → intents |
| `src/config/` | `Balance`: every provisional tuning value |
| `src/settings/` | Settings persistence, graphics profiles, launch guard |
| `src/world/` | Procedural diorama |
| `src/egg/`, `src/incubation/`, `src/temperature/` | Egg body and reactions; pure incubation and temperature models |
| `src/creature/` | Procedural species models, needs, mind (traits and skills), behaviour, nav grid |
| `src/activities/` | Homestead stations: garden plots, well, kitchen, bowl, trough, droppings, bedding, knockable props |
| `src/interaction/` | Interactables, pickups, held items, per-player focus and prompts |
| `src/lifecycle/` | Phases egg → hatching → creature → farewell → summary; the balloon |
| `src/progress/` | Upbringing score; keeper points, ranks and album |
| `src/recovery/` | Fall detection, tumble and parachute return |
| `src/player/`, `src/camera/` | Gardener and orbit camera |
| `src/ui/` | HUD, need icons, main menu, summary, dev panel |
| `src/audio/` | Soundscape |
| `src/assets/` | `AssetResolver`: `custom/` overrides over `template_` defaults |
| `src/dev/` | Screenshot tour and bots (command-line only) |
| `launchers/` | Windows launch scripts, shipped next to the exe |
| `tools/` | Generators for the default texture and sounds; creature preview |
| `tests/` | Headless tests and the playtest checklist (`tests/README.md`) |

## Replacing art and sound

Drop files into `custom/graphics/` or `custom/audio/`, either in the project or next to `EggHouse.exe`, then restart.

- `egg_shell.png` replaces the egg texture.
- `<name>.ogg` or `<name>.wav` replaces any `assets/audio/template_<name>` sound. For example, `farewell_music.ogg` replaces the balloon music.

## Working rules

Development follows `CLAUDE.md` and `docs/`: guidelines, design workflow, project brief, backlog and balance notes.
