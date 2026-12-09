# Testing baseline (Godot 4)

Testing starts with the **first implemented module**, not with speculative starter-pack scaffolding.

- Pick **GUT or GdUnit4**, compatible with the pinned Godot 4.x minor version, once in `docs/PROJECT_BRIEF.md`.
- A **module** is an implemented component with one responsibility (usually `src/<module>/`). Give its essential logic headless automated tests where feasible.
- An **important interaction** is a contract between two or more modules that affects gameplay/state. Add automated integration tests for those contracts, updating them when either side changes.
- Visual, animation, audio and control **feel** also require a short, relevant **manual checklist**, since headless tests cannot establish quality of presentation.
- Document exact commands to run logic tests headlessly, and keep tests practical. Do not claim tests passed if Godot, the runner or dependencies are unavailable; state **not run and why**.
- Asset resolver tests must cover override precedence, missing/invalid fallback, supported formats and override-root selection, using an injected temporary folder (see `assets/README.md`). Exported-game verification follows guideline 4; if no export was approved, report it as pending.

## EggHouse commands (Pilot 001)

GUT and GdUnit4 could not be downloaded in the pilot's build environment, so a minimal runner (`tests/run_tests.gd`, base class `tests/test_case.gd`) runs every `test_*` method in `tests/unit/` and `tests/integration/`. It exits 0 when all pass, 1 otherwise.

```
godot --headless --path . --import          # once, refreshes the class cache
godot --headless --path . --script res://tests/run_tests.gd
```

- `tests/unit/test_egg_temperature.gd`: heat, cool, insulation, ambient drift, labels.
- `tests/unit/test_asset_resolver.gd`: override precedence, missing/invalid fallback, PNG/OGG/WAV, override-root selection; uses a temporary folder under `user://`, never `custom/`. Expected log noise: decoder errors and `push_warning` lines from the invalid-file cases.
- `tests/integration/test_egg_care.gd`: zone → temperature contract, egg warming inside a zone, gardener pushing the egg so that it rolls.

Smoke tests through the real diorama (dev tools, command-line only):

```
godot --headless --path . -- --autoplay           # bot rolls the egg through every station; exit 0 = all legs reached
godot --path . -- --shots=/absolute/output/dir    # renders the screenshot tour (needs a GPU / Vulkan)
```

Manual feel checklist: walk on grass and paths (footstep sounds differ); push the egg around the plaza and into each station; watch the temperature panel and shell (warm glow, frost, wet sheen); listen (F/Space) next to the egg; zoom fully in/out and rotate behind the cottage and greenhouse (scenery fades instead of hiding the gardener); recall the egg (R); keyboard-only play using arrows, Q/E, PgUp/PgDn, Z/X.
