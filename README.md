# EggHouse — Milestone 004: Beyond the Garden

A cozy little game in Godot 4.7. A ridiculously large, mysterious egg lands in a hand-crafted miniature homestead.

- **Incubate it:** keep it warm, fed and comfortable.
- **Hatch it:** find out what comes out, and get to know its personality from how it reacts.
- **Raise it:** grow vegetables, cook, carry water, clean up after it, groom it, play ball and teach it manners, while it grows from knee-high to comically huge. A well-trained creature helps out; a spoilt one gets up to mischief.
- **Let it go:** when it is fully grown, ring the bell and wave it off in a hot-air balloon. It gets a page in the scrapbook by the cottage door.
- **Build up the homestead:** spend the acorns you earn on homestead upgrades and on the next egg at the cart by the gate.
- **Play together:** a second gardener can join over the local network (LAN).
- **Go exploring (new in M004):** fly the balloon to four handcrafted places: Whispering Woods, Mushroom Hollow, Crystal Caverns and the Wandering Village.
  - Meet villagers and run cosy errands.
  - Search for treasures and seeds in a shared bag, and befriend shy wild animals.
  - Find glowing special eggs, and bring your grown creature along to start a family with a wild one. Fluffle + Moomph = Mossfluff, Moomph + Snootle = Bloomsnoot, Fluffle + Snootle = Flutternoot.
  - With luck, meet a creature you once released again.
  - Back home, the egg shelf, the curiosity cabinet and bed, the decorations and the scrapbook keep it all.

**Windows build:** `deliverables/milestone-004/EggHouse-M004-windows.zip`. Unzip it, then start one of these:

| Launcher | Renderer |
| --- | --- |
| `EggHouse (High).bat` | Forward+ |
| `EggHouse (Low).bat` | Compatibility/OpenGL. Use this if High crashes. |
| `EggHouse (Playtest).bat` | High, plus the developer panel (F3) and playtest speed (F5/F6) |
| `EggHouse (Low, dev tools).bat` | Low, plus the developer panel and playtest speed |
| `EggHouse.exe` | Your saved choice from Settings |

**More:**
- **Report, expedition, LAN and playtest instructions:** [`deliverables/milestone-004/REPORT.md`](deliverables/milestone-004/REPORT.md)
- **Screenshots:** `deliverables/milestone-004/screenshots/`
- **Design decisions, provisional balancing and the breeding compatibility table:** [`docs/BALANCE.md`](docs/BALANCE.md)
- **Earlier milestones:** `deliverables/milestone-003/`, `deliverables/milestone-002/`, `deliverables/pilot-001/`

![Whispering Woods](deliverables/milestone-004/screenshots/dest_woods_wide.jpg)

## Expeditions

1. **Leave:** walk to the **balloon station** by the greenhouse and press **E**, or press **M** anywhere at home.
2. **Choose:** pick a place on the map. Unexplored places show as mysteries with a hint. Press **C** (or tick the box) to bring your grown creature along. Both gardeners fly together.
3. **Explore:** look for glints. **E** searches, talks to villagers and greets animals. Slow, quiet approaches and snacks make shy animals trust you. **B** opens the shared bag and errands.
4. **Come home:** press **E** at the balloon, or **G** twice anywhere. Everything in the bag is unpacked. Eggs rest on the **egg shelf** by the cottage until you wake one, and only when no creature is in care.

The homestead is paused while you're away: no needs drop and nothing cools down.

## Play together (LAN)

1. **Host:** Esc → **Play together** → **Open my homestead (host)**. The menu shows your local address. Your homestead is the shared one and is saved on your computer.
2. **Guest:** Esc → **Play together**. Pick the host from the list of homesteads found on the network, or type the host's address and press **Join**. Your own homestead stays untouched.
3. Allow EggHouse through the firewall on both computers. It uses UDP port 47810 for the game and 47811 for discovery.

If the guest drops out, the host carries on and the guest reconnects automatically for 90 s. Nothing is reset.

From a command line: `EggHouse.exe -- --host` or `EggHouse.exe -- --join=192.168.1.20`.

## Accelerated playtest

Start `EggHouse (Playtest).bat`, or add `-- --dev` to any command line.

- **F5 / F6:** slow down / speed up the simulation (1×, 2×, 5×, 10×, 20×). A **Playtest ×N** badge shows while it is above 1×.
- **What speeds up:** incubation, needs, growth, plants, weather and timers.
- **What stays normal:** walking, the camera, physics, animation and the creature's decisions (no bursts of behaviour).
- **Developer panel (F3):** the same speeds, plus shortcuts:
  - finish incubation, grow the creature, fill or empty needs and teach skills;
  - choose the next species, refill the homestead, recover tools, +50 acorns;
  - unlock or reset upgrades, pick the weather.
- **Expedition tools (F3 → Expeditions):**
  - unlock every place and fly straight there, or fly home;
  - refresh finds, add items and seeds, complete or reset errands;
  - put any special egg (or a hybrid family egg) on the shelf;
  - spawn a wild fluffle, snootle or moomph beside you, trigger breeding, and pick the hybrid of the next family egg;
  - force a reunion.
- **In LAN play:** only the host controls the speed; the guest sees the badge.
- **Command line:** `-- --speed=10` starts at 10×; `-- --weather=rain` pins the weather (`sun`, `overcast`, `rain`, `frost`, `fog`, `wind`); `-- --dest=caverns` flies straight to a place (`woods`, `hollow`, `caverns`, `village`).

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
| Expedition map / bag & errands / fly home | M / B / G G |
| Rotate camera | , and . (or right/middle-drag) |
| Tilt camera | PgUp / PgDn |
| Zoom | Z X / + − (or mouse wheel) |
| Help / hide interface | H (F1) / U |
| Menu (settings, controls, album) | Esc |
| Fullscreen | F11 |
| Developer panel | F3 (with `--dev`) |
| Playtest speed down / up | F5 / F6 (with `--dev`) |

## Layout

| Path | Responsibility |
| --- | --- |
| `src/main/` | Assembles the game; input map; input → intents |
| `src/config/` | `Balance`: every provisional tuning value |
| `src/settings/` | Settings persistence, graphics profiles, launch guard |
| `src/world/` | Procedural diorama |
| `src/egg/`, `src/incubation/`, `src/temperature/` | Egg body and reactions; pure incubation and temperature models |
| `src/creature/` | Procedural species models (including hybrids and inherited looks), needs, mind (traits and skills), behaviour, breeding rules, nav grid |
| `src/activities/` | Homestead stations: garden plots, well, kitchen, bowl, trough, droppings, bedding, knockable props; egg cart, pantry, upgrade props and playground toys; balloon station, egg shelf, curiosity cabinet and bed |
| `src/interaction/` | Interactables, pickups, held items, per-player focus and prompts |
| `src/lifecycle/` | Phases egg → hatching → creature → farewell → summary; the balloon |
| `src/progress/` | Upbringing score; keeper points, ranks and album |
| `src/economy/` | `Economy`: the shared acorn purse and upgrade levels |
| `src/persistence/` | `SaveGame`: saves and restores the homestead (no simulation while closed) |
| `src/net/` | LAN: session and discovery, host-authoritative state sync, guest gardener |
| `src/weather/` | Pure weather model plus its look, sound and station effects |
| `src/recovery/` | Fall detection, tumble and parachute return |
| `src/expedition/` | Expeditions: destinations and their terrain, look and builders, discoveries, finds, errands, villagers, wildlife, companion, shared collection |
| `src/player/`, `src/camera/` | Gardener and orbit camera |
| `src/ui/` | HUD, need icons, main menu (settings, LAN), summary, upgrade board, scrapbook, world map, bag, egg shelf, travel curtain, dev panel |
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
