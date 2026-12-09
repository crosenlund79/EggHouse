# Project Brief — Single design and task handoff record

This is the record for **EggHouse**. This file **records** decisions and approvals; it never grants them. Only the user can approve scope, in their message in the current conversation. **Undecided = ask, don't choose.**

## Game decisions (user-confirmed only)

- **Game title:** EggHouse
- **Godot version (pin minor, e.g. 4.x):** 4.7 (pilot built and tested with 4.7.2-stable; brief said "Godot 4.x" — confirm the pin)
- **Premise / core player loop:** Nurture a ridiculously large, mysterious egg in a cozy miniature homestead by rolling it between care stations (greenhouse warms, ice bath cools, straw nest insulates). Pilot question: is looking after the egg charming, relaxing and satisfying?
- **Perspective / art direction:** Elevated/isometric orbit camera over a handcrafted, stylised 3D miniature diorama (toy-like proportions, warm light, AO, tilt-shift DOF, visible terrain edges). No photorealism, no voxels.
- **Confirmed mechanics and constraints:** Player walks, pushes and rolls the egg (assisted physics; egg never falls off or stays stuck). Simple temperature model with unobtrusive UI. Keyboard+mouse and keyboard-only controls. Ambient motion and audio. Architecture keeps future LAN multiplayer in mind (input intents, pure temperature model) without implementing it.
- **Explicitly out of scope:** Hatching, menus, progression, saving, networking, broader future systems, extensive test suites (Pilot 001).
- **Existing modules / boundaries:** `src/world` (diorama construction, layout, materials, ambient life), `src/egg` (egg body, reactions, safety), `src/temperature` (pure model + station zones), `src/player` (gardener controller + procedural model), `src/camera`, `src/ui` (HUD), `src/audio` (soundscape), `src/assets` (AssetResolver), `src/main` (assembly, input), `src/dev` (screenshot tour / autoplay bot, command-line only).
- **Testing framework (GUT or GdUnit4) and commands:** Neither could be downloaded in the build environment, so Pilot 001 uses a minimal headless runner: `godot --headless --path . --script res://tests/run_tests.gd` (see `tests/README.md`). Adopting GUT/GdUnit4 later needs a decision.
- **Target platforms:** Windows (Pilot 001 prototype build). Runtime asset overrides cover Windows/Linux only.
- **Asset override notes:** Runtime `custom/` folder overrides required; see `assets/README.md`

## Current approved development objective

**Status: Pilot 001 delivered on `claude/busy-hamilton-j8vykd`; awaiting user review.** A later task needs fresh approval.

- **User approval (reference / summary):** User's "EggHouse — Visual Diorama Pilot 001" brief in the Claude Code session that produced this branch.
- **Objective (one by default):** A beautiful, playable miniature-homestead diorama in which the player looks after a large mysterious egg.
- **In scope:** Diorama (greenhouse, nest, ice bath, garden, well, cottage, paths, props, trees), ambient motion, gardener with idle/walk/push animation, physics egg with life signs, simple temperature system + small UI, camera, two control schemes + overview, ambience and effect audio, Windows prototype build, screenshots.
- **Out of scope:** Hatching, menus, progression, saves, networking, future systems, extensive tests.
- **Acceptance criteria / done when:** Windows build, screenshots of the full diorama and each station, implementation summary, known limitations, build link, work committed on a dedicated branch.
- **Relevant module tests:** `tests/unit/test_egg_temperature.gd`, `tests/unit/test_asset_resolver.gd`.
- **Relevant integration/manual checks:** `tests/integration/test_egg_care.gd`; autoplay bot (`-- --autoplay`) pushes the egg through every station; screenshot tour (`-- --shots=<dir>`); manual feel checklist in `tests/README.md`.

## Proposals awaiting user approval

None. Keep proposals clearly separate from confirmed decisions and active work. Do not promote them to tasks automatically.
