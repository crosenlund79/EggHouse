# EggHouse — Visual Diorama Pilot 001

A cozy pilot in Godot 4.7: look after a ridiculously large, mysterious egg in a hand-crafted miniature homestead. Roll it between the greenhouse (warm), the ice bath (cold) and the straw nest (insulating), listen to it, and watch it react.

- **Windows build:** [`deliverables/pilot-001/EggHouse-Pilot001-windows.zip`](deliverables/pilot-001/EggHouse-Pilot001-windows.zip) (unzip and run `EggHouse.exe`)
- **Screenshots:** [`deliverables/pilot-001/screenshots/`](deliverables/pilot-001/screenshots/)

![Diorama overview](deliverables/pilot-001/screenshots/01_overview.jpg)

## Run from source

Open the folder in Godot 4.7 (Forward+) and press Play, or `godot --path .`

## Controls

| Action | Keyboard + mouse | Keyboard only |
| --- | --- | --- |
| Walk | W A S D | Arrow keys |
| Push / roll the egg | walk into it | walk into it |
| Rotate camera | Right/middle-drag, Q E | Q E |
| Tilt camera | Right/middle-drag | PgUp PgDn |
| Zoom | Mouse wheel | Z X (+ −) |
| Listen to the egg | F | Space |
| Call the egg back | R | R |
| Controls overview / hide interface | H (F1) / U | H (F1) / U |
| Fullscreen | F11 | F11 |

## Layout

| Path | Responsibility |
| --- | --- |
| `src/main/` | Assembles the scene, input map, input → intents |
| `src/world/` | Procedural diorama: layout, terrain, buildings, stations, vegetation, props, ambient life, materials |
| `src/egg/` | Egg rigid body: assisted rolling, shell reactions, life signs, safety respawn |
| `src/temperature/` | Pure temperature model and station zones |
| `src/player/` | Gardener controller and procedural animated model |
| `src/camera/`, `src/ui/`, `src/audio/` | Orbit camera, HUD, soundscape |
| `src/assets/` | `AssetResolver`: `custom/` overrides over `template_` defaults (see `assets/README.md`) |
| `src/dev/` | Screenshot tour and autoplay bot (command-line flags only) |
| `shaders/` | Stylised world, foliage, grass, water, glass, egg, smoke shaders |
| `tools/` | Python generators for the default texture and sounds |
| `tests/` | Headless tests (`tests/README.md`) |

## Replacing art and sound

Drop files into `custom/graphics/` or `custom/audio/` (in the project, or next to `EggHouse.exe`) and restart. Names: `egg_shell.png`, and `<name>.ogg`/`.wav` for any `assets/audio/template_<name>` sound.

## Working rules

Development follows `CLAUDE.md` and `docs/` (guidelines, design workflow, project brief, backlog).
