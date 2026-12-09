# Testing baseline (Godot 4)

Testing starts with the **first implemented module**, not with speculative starter-pack scaffolding.

- Pick **GUT or GdUnit4**, compatible with the pinned Godot 4.x minor version, once in `docs/PROJECT_BRIEF.md`.
- A **module** is an implemented component with one responsibility (usually `src/<module>/`). Give its essential logic headless automated tests where feasible.
- An **important interaction** is a contract between two or more modules that affects gameplay/state. Add automated integration tests for those contracts, updating them when either side changes.
- Visual, animation, audio and control **feel** also require a short, relevant **manual checklist**, since headless tests cannot establish quality of presentation.
- Document exact commands to run logic tests headlessly, and keep tests practical. Do not claim tests passed if Godot, the runner or dependencies are unavailable; state **not run and why**.
- Asset resolver tests must cover override precedence, missing/invalid fallback, supported formats and override-root selection, using an injected temporary folder (see `assets/README.md`). Exported-game verification follows guideline 4; if no export was approved, report it as pending.

## EggHouse commands

GUT and GdUnit4 could not be downloaded in the build environment. Instead, a minimal runner (`tests/run_tests.gd`, base class `tests/test_case.gd`) runs every `test_*` method in `tests/unit/` and `tests/integration/`. It exits 0 when all pass, 1 otherwise.

```bash
godot --headless --path . --import
```

Run that once, to refresh the class cache. Then:

```bash
godot --headless --path . --script res://tests/run_tests.gd
```

**Unit tests:**
- `tests/unit/test_egg_temperature.gd`: heat, cool, insulation, ambient drift, labels.
- `tests/unit/test_asset_resolver.gd`:
  - Covers override precedence, missing/invalid fallback, PNG/OGG/WAV, and override-root selection.
  - Uses a temporary folder under `user://`, never `custom/`.
  - Expected log noise: decoder errors and `push_warning` lines from the invalid-file cases.
- `tests/unit/test_care_models.gd` (M002):
  - Incubation: good vs poor care, temperature bands, stall without regression, ETA and completion.
  - Creature needs: size-scaled decay that never goes negative; sleep and affection.
  - Mind: rewarded vs unrewarded training, trait vs learned mischief, prank context.
  - Upbringing score and fall penalties; keeper progress and ranks.
  - Recipes and fall-detection rules.

**Integration tests:**
- `tests/integration/test_egg_care.gd`: zone → temperature contract, egg warming inside a zone, gardener pushing the egg.
- `tests/integration/test_care_loop.gd` (M002):
  - Two gardeners sharing stations (LAN structure).
  - Garden plot cycle: sow → water → grow → harvest.
  - Creature eats from the bowl and drinks from the trough.
  - Command and reward window.
  - Nav grid.
  - Interaction prompts.

### Smoke runs through the real game (dev tools, command-line only)

**Autoplay bot.** Rolls the egg through every station; exit 0 means all legs reached.

```bash
godot --headless --path . -- --autoplay
```

**Lifecycle bot (M002).** Plays one whole cycle and exits 0 when every check passes. Takes about 15 minutes headless.
1. The egg and the gardener fall off and come back, each penalised once.
2. Harvest and feed the egg; warm it in the greenhouse, then the nest; incubation completes and the egg hatches.
3. Bowl, trough, cooking, garden, well, brushing, scooping, bedding, Come plus reward, ball, Bed, until the creature is fully grown.
4. Bell, farewell, then the summary, which includes the fall penalty.
5. A new egg lands.

```bash
godot --headless --path . -- --lifecycle
```

Add `=/absolute/dir` (`--lifecycle=/absolute/dir`) to also render screenshots. That needs a GPU or Vulkan.

**Screenshot tour of the diorama.**

```bash
godot --path . -- --shots=/absolute/output/dir
```

Both graphics profiles can be forced from the command line:
- `--rendering-method forward_plus` (High)
- `--rendering-method gl_compatibility` (Low)

### Prioritised manual playtest checklist (Milestone 002)

1. **Launchers on Windows:**
   - `EggHouse (Low).bat` starts straight into Low on the laptop that crashed with the default renderer.
   - `EggHouse (High).bat` works on a desktop GPU.
   - Settings → Low → "Restart now" switches; plain `EggHouse.exe` then keeps Low.
   - After a crashed High start, the next start falls back to Low and Settings says so.
2. **First ten minutes:**
   - Is it clear what to do? Check the prompts (`[E] …`), the highlight ring, the egg card (progress, "hatching in about N min", what is holding it back) and the contextual tips.
3. **Egg handling:**
   - Push the egg into the greenhouse, the nest and the ice bath through their entrances.
   - Does it feel responsive but heavy, with no overshoot or drift?
   - Does it settle in the station?
4. **Falling:**
   - Push the egg, and walk the gardener, off the island edge.
   - The tumble should be funny, the return safe, and the message mild.
   - Exactly one penalty per fall.
   - Incubation progress is kept.
5. **Hatching moment:**
   - Escalating wobbles, taps and hops, then cracks near the end.
   - Shake, burst, fanfare, the reveal of an unknown species, and the name card.
   - Does it feel rewarding?
6. **Creature charm:**
   - Watch idle, walk, eat, sleep and play.
   - Happy and sad reactions, voice, emotes, tears.
   - Is the personality (playful / lazy / mischievous / timid) noticeable?
   - Try all three species (dev panel → next species).
7. **Care loop:** the full chain of gardening, well, kitchen, bowl, trough, droppings, bedding, brush and wash, ball, petting and bedtime.
   - Is each action understandable without the help sheet?
   - Is anything tedious (e.g. two waterings per bed)?
8. **Training:**
   - Untrained, it should be funny: stealing veg, knocking things over, odd naps, whining, snatching food.
   - Rewarding with F after a command, or when it uses the bowl, bed or potty, visibly improves manners over a session.
9. **Growth:**
   - Hatchling → juvenile → adult → fully grown, with growing size, footsteps and appetite.
   - At full size: camera shake on stomps; is it funny rather than annoying?
10. **Farewell:**
    - Ring the bell twice. The balloon basket should fit the creature.
    - The look back, tears and whimper, the wave, the music, drifting away.
    - Is it a little sad?
11. **Summary and new egg:**
    - Score breakdown, stars, keeper points and rank.
    - "Find another mysterious egg" brings a new egg by parachute.
    - The album in the menu lists the creature.
12. **Keyboard-only session:** arrows, E, Q, F, 1–3, `,` and `.`, PgUp/PgDn, Z/X, Esc, H.
13. **Pacing:**
    - Incubation should take about 7–12 min and growth about 20–30 min. Note what feels too slow or too fast (`docs/BALANCE.md`).
    - The dev panel (F3) can speed things up for checking.
