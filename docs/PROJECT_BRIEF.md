# Project Brief — Single design and task handoff record

This is the record for **EggHouse**. This file **records** decisions and approvals; it never grants them. Only the user can approve scope, in their message in the current conversation. **Undecided = ask, don't choose.**

## Game decisions (user-confirmed only)

- **Game title:** EggHouse
- **Godot version (pin minor, e.g. 4.x):** 4.7 (pilot built and tested with 4.7.2-stable; brief said "Godot 4.x" — confirm the pin)
- **Premise / core player loop:** Nurture a ridiculously large, mysterious egg in a cozy miniature homestead by rolling it between care stations (greenhouse warms, ice bath cools, straw nest insulates). Pilot question: is looking after the egg charming, relaxing and satisfying?
- **Perspective / art direction:** Elevated/isometric orbit camera over a handcrafted, stylised 3D miniature diorama (toy-like proportions, warm light, AO, tilt-shift DOF, visible terrain edges). No photorealism, no voxels.
- **Milestone 002 loop (user brief "A Little Life"):** Acquire → Incubate → Hatch → Nurture → Train → Grow → Release → Acquire. Three original species, four personality traits independent of species, six needs (no death), physical care activities (garden, well, kitchen, bowl/trough, droppings, bedding, grooming, ball, petting, sleep), learned behaviour with Come/Stay/Bed and positive reinforcement, four growth stages up to comically huge, voluntary hot-air-balloon farewell, upbringing score with lightweight keeper points and ranks. Provisional values and design decisions: `docs/BALANCE.md`.
- **Graphics profiles (M002):** High = Forward+; Low = Compatibility/OpenGL. Chosen in the main menu (applies after restart) or forced by the launch scripts (`--rendering-method`).
- **Falling (M002):** No invisible boundaries; the player and the egg can fall, tumble humorously and return by parachute. A modest penalty applies once per incident. No egg loss and no incubation reset. (Supersedes the pilot's "egg never falls off".)
- **Confirmed mechanics and constraints:** Player walks, pushes and rolls the egg (assisted physics; egg never falls off or stays stuck). Simple temperature model with unobtrusive UI. Keyboard+mouse and keyboard-only controls. Ambient motion and audio. Architecture keeps future LAN multiplayer in mind (input intents, pure temperature model) without implementing it.
- **Milestone 003 decisions (user brief "Better Together"):**
  - Host-authoritative 2-player LAN using Godot's high-level multiplayer: discovery and direct IP, individual cameras and colours, reconnect without resetting the cycle, per-player fall recovery with a shared penalty. Single player stays fully supported.
  - Shared acorns are earned by nurturing and releasing, and spent on eggs, upgrades and tool recovery. The game never soft-locks and nothing is simulated while it is closed.
  - Eight visible homestead upgrades. A physical egg cart; one egg or creature at a time.
  - Personality facets independent of species, discovered through reactions. Learned behaviour versus mischief.
  - Weather: sun, overcast, rain, frost, fog, wind.
  - Scrapbook with naming. Improved expressions and farewell; no new species.
  - Accelerated playtest mode at 1/2/5/10/20×, simulation only, host-controlled.
  - Details and values: `docs/BALANCE.md`.
- **Milestone 004 decisions (user brief "Beyond the Garden"; the user delegated minor creative and implementation choices):**
  - **World and travel:**
    - Separate handcrafted diorama destinations, not an open world.
    - A drawn world map with discovered and mysterious places; balloon station travel.
    - Only the active place is loaded; the homestead pauses while away (nothing simulated, no punishment).
  - **Destinations and co-op:**
    - Four places: Whispering Woods, Mushroom Hollow, Crystal Caverns, Wandering Village.
    - Co-op: travel together, explore independently, with a shared bag, discoveries and errands (host-authoritative, synced).
    - Easy return from anywhere; no stranding.
  - **Discoveries and errands:**
    - Mixed handcrafted and random spots, varying per visit; rare finds with distinct light and sound.
    - Seven villagers with short humorous dialogue and data-driven errands: no combat, timers or punishment.
  - **Wildlife:** wanders, rests, eats and plays, and reacts to players. Shy animals warm up over time; snacks and gentle greetings help. No hunting.
  - **Special eggs and storage:**
    - Six special eggs (Sunstone, Twilight, Frostborn, Celestial, Wildbloom, Prismatic). Each has its own look, sound, motion and incubation needs, and never reveals the creature.
    - A physical egg shelf for dormant eggs. One active egg or creature at a time; no loss or duplication.
  - **Breeding:**
    - Predefined hybrids: Mossfluff (fluffle + moomph), Bloomsnoot (moomph + snootle), Flutternoot (fluffle + snootle).
    - Controlled random inheritance, with occasional variations.
    - Breeding happens through a voluntary, family-friendly encounter between an adult companion and a befriended wild creature.
  - **Reunions:** released creatures appear now and then, recognise the players and can breed.
  - **Homestead additions:** curiosity bed for exotic seeds, cabinet improvements from materials, toys, treats and decor. No free building or crafting trees.
  - **Scrapbook sections:** Raised, Breeds, Special eggs, Places, Treasures, Encounters, with subtle hints for unknown entries.
  - **Audio and graphics:** per-place ambience and event sounds (synthesised placeholders); High and Low both supported.
  - **Excluded:** combat, survival, open world, complex genetics or inventory, crafting trees, multiple active creatures, matchmaking, punishing time limits.
  - Details and values: `docs/BALANCE.md`.
- **Explicitly out of scope:** Pilot 001 excluded hatching, menus, progression, saving, networking and broader systems. Milestone 002 excludes combat, matchmaking, complex crafting, skill trees, multiple simultaneous creatures, large new environments, an economy and networking (structure only).
- **Existing modules / boundaries:** `src/world` (diorama construction, layout, materials, ambient life), `src/egg` (egg body, reactions, safety), `src/temperature` (pure model + station zones), `src/player` (gardener controller + procedural model), `src/camera`, `src/ui` (HUD), `src/audio` (soundscape), `src/assets` (AssetResolver), `src/main` (assembly, input), `src/dev` (screenshot tour / autoplay bot / lifecycle bot, command-line only). Added in M002: `src/config` (Balance), `src/settings` (GameSettings, GraphicsProfile), `src/incubation`, `src/creature` (model, needs, mind, species, nav grid), `src/activities` (homestead stations, garden plots, kitchen, bowl, trough, droppings, knockables), `src/interaction` (Interactable, Pickup, InteractionSystem, Items), `src/lifecycle` (LifeCycle, Balloon), `src/progress` (Upbringing, KeeperProgress), `src/recovery` (FallRecovery, Parachute). Added in M003: `src/net` (Net, NetSession, NetSync, NetGame), `src/economy` (Economy), `src/persistence` (SaveGame), `src/weather` (WeatherModel, Weather); egg cart, pantry, upgrade props and toys in `src/activities`; upgrade board and scrapbook in `src/ui`. Added in M004: `src/expedition` (Expedition controller, Destinations, DestinationWorld and the four place builders, DestTerrain, DestLook, DiscoverySpot, Loot, Quests, Collection, Npc, WildCreature, CritterModel, Companion); `SpecialEggs` in `src/egg`; `Breeding` and `CreatureLook` in `src/creature`; balloon station, egg shelf, curiosity cabinet and bed in `src/activities`; world map, bag, egg shelf panel and travel curtain in `src/ui`; expedition bot in `src/dev`.
- **Testing framework (GUT or GdUnit4) and commands:** Neither could be downloaded in the build environment, so Pilot 001 uses a minimal headless runner: `godot --headless --path . --script res://tests/run_tests.gd` (see `tests/README.md`). Adopting GUT/GdUnit4 later needs a decision.
- **Target platforms:** Windows (prototype builds; M003 adds 2-player LAN). Runtime asset overrides cover Windows/Linux only.
- **Asset override notes:** Runtime `custom/` folder overrides required; see `assets/README.md`

## Current approved development objective

**Status: Milestone 004 delivered on `claude/busy-hamilton-j8vykd`; awaiting user review.** A later task needs fresh approval. Earlier milestones were approved in the same session: Pilot 001 (commit `bbe12bc`), Milestone 002 (`862f7fc`) and Milestone 003 (`7f9b8bd`).

- **User approval (reference / summary):** The user's "EggHouse — Milestone 004: Beyond the Garden" brief in the Claude Code session that produced this branch.
  - Continue on the existing branch and build on M003; one combined milestone.
  - Work autonomously; make reasonable creative and technical decisions without approval for minor choices.
  - Follow the implementation order travel → environments → NPCs/discoveries/quests → eggs/storage → wildlife → crossbreeding → reunions → homestead/scrapbook → audio/visuals/performance → validation.
- **Objective:** Cooperative expeditions to four destinations: villagers, discoveries and errands, wildlife, special eggs and egg storage, crossbreeding into three hybrids, reunions, homestead integration and scrapbook sections. Audio and visuals; LAN sync and persistence for everything new; playtest dev tools.
- **In scope (user brief sections 1–21):** everything listed under "Milestone 004 decisions" above, plus:
  - Dev tools: unlock and travel, spawn special eggs, refresh finds, spawn wild creatures, trigger breeding and pick the hybrid, force reunions, complete or reset errands, add items and seeds.
  - Playtest speed kept, not affecting movement, camera or physics.
  - Windows build, screenshots, report, compatibility overview, checklist, limitations, balance values.
- **Out of scope:** combat, survival, open world, complex genetics, complicated inventory, crafting trees, multiple active creatures, matchmaking, punishing time limits. All earlier features are preserved.
- **Acceptance criteria / done when:**
  - Windows build with High and Low launch options.
  - Screenshots of every place, the special eggs and the hybrids.
  - Concise report with the species compatibility overview, a prioritised playtest checklist, known limitations and provisional balancing.
  - Focused validation of co-op travel, discoveries, quests, egg recovery, crossbreeding, hybrid hatching, persistence and reunions; anything not validated is disclosed.
  - Committed and pushed on the existing branch.
- **Relevant module tests:**
  - `tests/unit/test_expedition.gd` (loot, bag, collection round trip, errands, special eggs, incubation shift, breeding rules and inheritance, destination data and terrain).
  - The earlier unit and integration tests.
- **Relevant integration/manual checks:**
  - Expedition bot (`--expobot`).
  - LAN bots extended with a co-op expedition (`--netbot=host|guest|guest2`).
  - Save bot extended with expedition state and a mid-trip save (`--savetest`).
  - Lifecycle and autoplay bots.
  - The M004 manual checklist in `tests/README.md`.

## Proposals awaiting user approval

None. Keep proposals clearly separate from confirmed decisions and active work. Do not promote them to tasks automatically.
