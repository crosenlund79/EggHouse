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
- **Explicitly out of scope:** Pilot 001 excluded hatching, menus, progression, saving, networking and broader systems. Milestone 002 excludes combat, matchmaking, complex crafting, skill trees, multiple simultaneous creatures, large new environments, an economy and networking (structure only).
- **Existing modules / boundaries:** `src/world` (diorama construction, layout, materials, ambient life), `src/egg` (egg body, reactions, safety), `src/temperature` (pure model + station zones), `src/player` (gardener controller + procedural model), `src/camera`, `src/ui` (HUD), `src/audio` (soundscape), `src/assets` (AssetResolver), `src/main` (assembly, input), `src/dev` (screenshot tour / autoplay bot / lifecycle bot, command-line only). Added in M002: `src/config` (Balance), `src/settings` (GameSettings, GraphicsProfile), `src/incubation`, `src/creature` (model, needs, mind, species, nav grid), `src/activities` (homestead stations, garden plots, kitchen, bowl, trough, droppings, knockables), `src/interaction` (Interactable, Pickup, InteractionSystem, Items), `src/lifecycle` (LifeCycle, Balloon), `src/progress` (Upbringing, KeeperProgress), `src/recovery` (FallRecovery, Parachute). Added in M003: `src/net` (Net, NetSession, NetSync, NetGame), `src/economy` (Economy), `src/persistence` (SaveGame), `src/weather` (WeatherModel, Weather); egg cart, pantry, upgrade props and toys in `src/activities`; upgrade board and scrapbook in `src/ui`.
- **Testing framework (GUT or GdUnit4) and commands:** Neither could be downloaded in the build environment, so Pilot 001 uses a minimal headless runner: `godot --headless --path . --script res://tests/run_tests.gd` (see `tests/README.md`). Adopting GUT/GdUnit4 later needs a decision.
- **Target platforms:** Windows (prototype builds; M003 adds 2-player LAN). Runtime asset overrides cover Windows/Linux only.
- **Asset override notes:** Runtime `custom/` folder overrides required; see `assets/README.md`

## Current approved development objective

**Status: Milestone 003 delivered on `claude/busy-hamilton-j8vykd`; awaiting user review.** A later task needs fresh approval. (Pilot 001: commit `bbe12bc`. Milestone 002: commit `862f7fc`. Both were approved earlier in the same session.)

- **User approval (reference / summary):** The user's "EggHouse — Milestone 003: Better Together" brief in the Claude Code session that produced this branch. It says to continue on the existing branch, that it is one combined milestone not to be divided into separate approvals, and to keep systems simple and modular. The brief text was cut off at "Where actual"; see `docs/BACKLOG.md`.
- **Objective:** Two-player LAN co-op, plus a shared acorn economy with persistence, homestead upgrades, an egg cart, creature individuality, learned behaviour versus mischief, richer activities, weather, a scrapbook, better creature expressions and an accelerated playtest mode.
- **In scope (user brief sections 1–16):**
  - LAN co-op (host-authoritative, discovery and direct IP, reconnect).
  - Acorns and persistence (no offline simulation).
  - Eight upgrades, visible in the diorama.
  - Egg cart (one egg or creature at a time).
  - Ten personality facets, discovered through reactions.
  - Obedience and helping versus mischief.
  - Playground toys; the garden sustains adults; a pantry for stockpiling.
  - Six weather types.
  - Scrapbook with naming.
  - Expressions and an emotional farewell.
  - Playtest speeds 1–20× (host-controlled).
  - UX, High/Low graphics, audio.
  - Windows build, instructions, screenshots, report, checklist, limitations, balance values.
- **Out of scope:** multiple creatures, separate homesteads, new species, matchmaking, complex crafting, free building, an elaborate economy. All earlier features are preserved.
- **Acceptance criteria / done when:**
  - Windows build with High, Low and Playtest launchers.
  - LAN host/join and accelerated-playtest instructions.
  - Screenshots.
  - Concise report with a prioritised playtest checklist, known limitations and provisional balance values.
  - The nurturing cycle, persistence, tool recovery and multiplayer sync validated.
  - Committed and pushed on the existing branch.
- **Relevant module tests:**
  - `tests/unit/test_economy.gd` (purse, fees, upgrades, cart rules, round-trips).
  - `tests/unit/test_weather_personality.gd` (weather model, facets, discoveries, pranks).
  - The earlier unit tests.
- **Relevant integration/manual checks:**
  - `tests/integration/*`.
  - LAN bots (`--netbot=host|guest|guest2`), save bot (`--savetest`), lifecycle bot (`--lifecycle`), autoplay bot (`--autoplay`).
  - Manual playtest checklist in `tests/README.md`.

## Proposals awaiting user approval

None. Keep proposals clearly separate from confirmed decisions and active work. Do not promote them to tasks automatically.
