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
- **Explicitly out of scope:** Pilot 001 excluded hatching, menus, progression, saving, networking and broader systems. Milestone 002 excludes combat, matchmaking, complex crafting, skill trees, multiple simultaneous creatures, large new environments, an economy and networking (structure only).
- **Existing modules / boundaries:** `src/world` (diorama construction, layout, materials, ambient life), `src/egg` (egg body, reactions, safety), `src/temperature` (pure model + station zones), `src/player` (gardener controller + procedural model), `src/camera`, `src/ui` (HUD), `src/audio` (soundscape), `src/assets` (AssetResolver), `src/main` (assembly, input), `src/dev` (screenshot tour / autoplay bot / lifecycle bot, command-line only). Added in M002: `src/config` (Balance), `src/settings` (GameSettings, GraphicsProfile), `src/incubation`, `src/creature` (model, needs, mind, species, nav grid), `src/activities` (homestead stations, garden plots, kitchen, bowl, trough, droppings, knockables), `src/interaction` (Interactable, Pickup, InteractionSystem, Items), `src/lifecycle` (LifeCycle, Balloon), `src/progress` (Upbringing, KeeperProgress), `src/recovery` (FallRecovery, Parachute).
- **Testing framework (GUT or GdUnit4) and commands:** Neither could be downloaded in the build environment, so Pilot 001 uses a minimal headless runner: `godot --headless --path . --script res://tests/run_tests.gd` (see `tests/README.md`). Adopting GUT/GdUnit4 later needs a decision.
- **Target platforms:** Windows (Pilot 001 prototype build). Runtime asset overrides cover Windows/Linux only.
- **Asset override notes:** Runtime `custom/` folder overrides required; see `assets/README.md`

## Current approved development objective

**Status: Milestone 002 delivered on `claude/busy-hamilton-j8vykd`; awaiting user review.** A later task needs fresh approval. (Pilot 001, approved earlier in the same session, was delivered in commit `bbe12bc`.)

- **User approval (reference / summary):** User's "EggHouse — Milestone 002: A Little Life" brief in the Claude Code session that produced this branch ("continue on the existing branch … work autonomously").
- **Objective:** Turn the pilot into a charming, repeatable loop: incubate an egg, hatch an unknown creature, care for it, train it, watch it grow, release it by balloon, start again.
- **In scope:**
  - Graphics profiles with direct launch options and a settings menu.
  - Easier egg handling.
  - Falling with recovery.
  - Incubation with an ETA and cracking.
  - Hatching.
  - Creatures: 3 species, 4 traits, 6 needs, behaviour, learned skills, growth.
  - Activities.
  - Farewell, score and summary.
  - LAN-ready structure.
  - Contextual UI.
  - Audio.
  - Dev tools.
  - Windows build, screenshots, report and playtest checklist.
- **Out of scope:** see the M002 exclusions above.
- **Acceptance criteria / done when:**
  - Windows build with reliable High/Low launch options.
  - Screenshots of the new gameplay and life stages.
  - Report, limitations and prioritised playtest checklist.
  - Design and balance notes.
  - Committed and pushed on the existing branch.
- **Relevant module tests:** `tests/unit/test_care_models.gd` (incubation, needs, mind, upbringing, progress, cooking, fall rules), plus the pilot tests.
- **Relevant integration/manual checks:**
  - `tests/integration/test_care_loop.gd`
  - Lifecycle bot (`-- --lifecycle[=shots dir]`), which plays one full cycle.
  - Manual playtest checklist in `tests/README.md`.

## Proposals awaiting user approval

None. Keep proposals clearly separate from confirmed decisions and active work. Do not promote them to tasks automatically.
