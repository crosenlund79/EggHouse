# EggHouse — Milestone 004 "Beyond the Garden": report

Built on Milestone 003 on branch `claude/busy-hamilton-j8vykd`. Everything from earlier milestones is kept: the egg, hatching, needs, training, growth, the farewell, falls and parachutes, LAN co-op, acorns and saving, upgrades, the egg cart, weather, the scrapbook, playtest speeds, and High/Low graphics.

> *"Come over here! Look what I've found!"*

## What you get

- **Windows build:** `EggHouse-M004-windows.zip`. Unzip it and start a launcher. `README.txt` inside covers expeditions, controls, LAN and playtest mode.

  | Launcher | What it starts |
  | --- | --- |
  | `EggHouse (High).bat` | Forward+ |
  | `EggHouse (Low).bat` | Compatibility/OpenGL |
  | `EggHouse (Playtest).bat` | High + developer panel (F3, now with an **Expeditions** section) + speed keys (F5/F6) |
  | `EggHouse (Low, dev tools).bat` | Low + the same tools |

- **Screenshots:** `screenshots/` (High unless the name ends in `_low`)
  - `dest_*`: the four places, wide and from the gardener's view.
  - `find_*`, `npc_*`, `wild_*`, `critter_*`: discoveries, villagers, animals.
  - `egg_*`: the six special eggs.
  - `breeds_lineup`, `hybrid_hatched_*`: all six breeds side by side, and a hybrid hatched from a family egg.
  - `breeding_encounter`, `reunion`: a family-to-be, and a released creature met again.
  - `home_*`: the balloon station, egg shelf and curiosity cabinet, and the curiosity bed.
  - `world_map`, `bag_errands`, `egg_shelf_panel`, `scrapbook_*`: the new panels and scrapbook sections.
- **Design notes, provisional balance and the full compatibility table:** `docs/BALANCE.md`, section "Milestone 004".
- **Prioritised playtest checklist:** `tests/README.md`, "Milestone 004".

## How to play an expedition

1. **Leave:** at home, walk to the **balloon station** (by the greenhouse) and press **E**, or press **M**. Pick a place on the map. Mysteries show a hint of how to find them. **C** brings your grown creature along. Both gardeners fly together.
2. **Explore** independently, each with your own camera:
   - **E** searches glinting spots, talks to villagers and greets animals.
   - **B** shows the shared bag and errands.
   - A find tells your friend: "Come over here! Your friend found …".
3. **Come home:** **E** at the balloon, or **G G** anywhere. The bag is unpacked; eggs rest on the **egg shelf** by the cottage. While you were away the homestead was paused: nothing dropped or cooled.

## What changed

1. **Travel and the world map:**
   - A balloon station at the homestead and a drawn parchment map with discovered and mysterious places.
   - A travel curtain (balloon over clouds) hides loading.
   - Only the active place is loaded. The homestead's nodes are hidden and their processing, physics and audio paused, so nothing is simulated. On return the place is freed.
2. **Four handcrafted places**, each a self-contained diorama island with its own sky, light, fog, colour grade, terrain and props:
   - **Whispering Woods:** mossy paths, bridges, a pond, standing stones.
   - **Mushroom Hollow:** giant glowing mushrooms, spores, soft magical light.
   - **Crystal Caverns:** a dark cave floor with glowing crystal clusters and pools.
   - **Wandering Village:** cottages, a market, a fountain and bunting.

   Woods and village are open from the start. The hollow and caverns are unlocked through errands.
3. **Villagers and errands:**
   - Seven characters: Professor Fern (botanist), Old Morel (mushroom collector), Opaline (egg specialist), Grandpa Turnip (elderly gardener), Mabel (merchant), Dr. Pemberton (creature researcher) and Mr. Curio (collector).
   - Each has short, silly lines, hints and breeding knowledge.
   - 13 data-driven errands with no timers or failure. Rewards: acorns, seeds, decor, tools, ingredients, special eggs, breeding notes, new places, and the egg cart selling sunstone eggs.
   - Mabel offers one trade per visit.
4. **Discoveries:**
   - 35 finds in eight kinds (seeds, ingredients, toys, decor, tools, minerals, lost belongings, artefacts), in a simple **shared bag**.
   - Handcrafted spots hold fixed finds that stay found. Random spots are reshuffled every visit.
   - Each spot is hidden in a bush, stone, mushroom ring, reeds, log, crystal, crate, pool or roots.
   - Rare finds get a light beacon, a big puff and a fanfare.
5. **Wildlife:**
   - Wild fluffles, snootles and moomphs, plus two critters (the prickly **bristlepuff** and the glowing cave **lumikin**).
   - They wander, eat, play, rest, notice you and approach when they trust you. Shy ones flee if you rush them and warm up if you stand quietly, greet them or offer a snack.
   - Befriended animals can be petted. No combat or hunting.
6. **Special eggs:** Sunstone, Twilight, Frostborn, Celestial, Wildbloom and Prismatic.
   - Each has its own shell pattern (rays, star freckles, frost veins, constellations, blossoms, an iridescent swirl), glow and sparkles, a hum, and a periodic chime-and-twirl.
   - Each has its own incubation needs (warmer, cooler, or extra nest comfort).
   - Eggs never reveal their creature. They come from glowing nests in places, from errands, and from the egg cart.
7. **Egg storage:**
   - A physical egg shelf by the cottage shows up to six dormant eggs.
   - Choosing one swaps it with the current egg, which keeps its progress.
   - Refused while a creature is in care. Nothing is lost or duplicated.
8. **Crossbreeding (compatibility below):**
   - Predefined pairs give three new breeds, each with its own model built from its parents' features: **Mossfluff**, **Bloomsnoot** and **Flutternoot**.
   - Inheritance is controlled-random: tint, pattern, glow, horns, personality, warm or cool preference and favourite food.
   - Occasional surprises: a parent's species, or a rare glimmering, little-horned or tufted variation.
9. **Breeding through wildlife:**
   - Bring a happy adult creature, befriend a compatible wild one, and introduce them.
   - They play, celebrate, and a family egg is found: voluntary and harmless.
   - Compatibility weighs species, maturity, happiness, trust, personality, warmth and place. A refusal always says why, kindly.
10. **Reunions:**
    - Released creatures (scrapbook pages) occasionally turn up in a place they would like. They show their name, "remember you!", can be greeted, can start a family, and are recorded.
11. **Homestead integration:**
    - A curiosity bed for exotic seeds: sunroot, glowberry, moonbean and puffcap crops.
    - A curiosity cabinet for station improvements made from finds (geode nest charm, amber egg lamp, golden trowel, copper kettle), for toys, treats and displays.
    - Decor placed around the homestead.
12. **Scrapbook sections:**
    - Raised, Breeds (live portraits), Special eggs, Places, Treasures, and Encounters & reunions, with a journal.
    - Unknown entries show silhouettes, "?" stickers and soft clues.
13. **Audio:** ambience for each place, with random accents. Sounds for discoveries, rare finds, errands, reunions, breeding, the glowing-egg hum and chime, villager murmurs and the critters. A missing file never blocks play.
14. **LAN, persistence and performance:**
    - The host decides each trip's plan from a seed and syncs it, so both machines build the same place. Wildlife and the companion are puppets on the guest.
    - Everything new is saved; a save taken mid-trip safely unpacks at home.
    - Glow lights are High only; particles and emission work in both profiles.
15. **Dev tools (F3 → Expeditions, or `--dest=`):**
    - Unlock all places and fly straight there.
    - Put any special or hybrid egg on the shelf; refresh finds.
    - Spawn compatible wild creatures, trigger breeding and pick the hybrid; force a reunion.
    - Complete or reset errands; add items and seeds.
    - Playtest speed still only affects the simulation, not movement, the camera or physics.

## Species compatibility overview

| | Fluffle | Snootle | Moomph |
| --- | --- | --- | --- |
| **Fluffle** | Fluffle | **Flutternoot** (village, caverns, woods) | **Mossfluff** (hollow, woods) |
| **Snootle** | **Flutternoot** | Snootle | **Bloomsnoot** (woods, hollow) |
| **Moomph** | **Mossfluff** | **Bloomsnoot** | Moomph |

**Where to find wild partners:**
- Woods: fluffle and snootle.
- Hollow: moomph and fluffle.
- Caverns: snootle.
- Village: moomph.

Critters (bristlepuff, lumikin) don't breed.

**Requirements:**
- Your creature is an adult (stage 2+) and happy (≥ 0.45). The wild one is befriended (trust ≥ 0.6).
- The score must reach ≥ 0.5. The favoured place helps (+0.12); matching personalities help (+0.15).
- One family egg per trip.

## Validation

| Check | Result |
| --- | --- |
| Unit and integration tests (`tests/run_tests.gd`) | VALIDATION_UNIT |
| Expedition bot, headless (`--expobot`): travel to all four places, homestead pause, villagers and errands, every spot searched into the bag, wildlife moving, trust, breeding → family egg → hybrid, reunion, return and unpack, shelf swap without loss, hybrid hatching with genes, six special eggs, panels | VALIDATION_EXPO |
| Expedition bot with screenshots, High (Forward+, software Vulkan) | VALIDATION_HI |
| Expedition bot with screenshots, Low (Compatibility) | VALIDATION_LOW |
| LAN bots (host, guest, rejoining guest) with a co-op expedition | VALIDATION_LAN |
| Save bot: expedition state plus a mid-trip save, quit and verify | VALIDATION_SAVE |
| Earlier bots: autoplay, lifecycle | VALIDATION_OLD |

**Not validated:**
- Real Windows hardware: the exe was cross-exported on Linux and not run on Windows.
- Two physical computers on a real network.
- Real-GPU frame rates.
- Human playtesting of balance and of how the new sounds feel.

## Known limitations

- Sounds are synthesised placeholders (the ElevenLabs quota is used up). Replace any of them via `custom/audio/<name>.ogg`.
- Wild creatures and the companion steer without pathfinding and may brush through small props.
- A destination is rebuilt procedurally on arrival (about 1–2 s, hidden by the curtain).
- The expedition balloon is large in top-down views.
- One family egg per trip, and one active egg or creature at a time (by design).
- Visuals were checked only with the Mesa software renderer.
- Smaller items: `docs/BACKLOG.md`.

## Provisional balancing (highlights; full list in `docs/BALANCE.md`)

- **Finds:**
  - Random spots per visit: 5. Rarity weights: 10 / 4 / 1.2.
  - Glowing-nest chance per visit: woods 0.30, hollow 0.35, caverns 0.55, village 0.10; +0.35 on the first visit.
- **Wildlife trust:**
  - Starts at 0.2. Greeting +0.16 × (1.15 − shyness); snack +0.3 × (1.2 − shyness/2); quiet company ≈ +0.01/s.
  - Friend at 0.8. Approaches at 0.5. Flees below 0.32 when rushed.
- **Breeding:** minimum score 0.5. Hybrid surprise (a parent's species) 12 %; rare variation 10 %.
- **Reunion** chance per trip: 0.22.
- **Special-egg temperature shifts:** sunstone +4 °C, wildbloom +1, twilight −2, frostborn −9. Comfort exponents: twilight 1.6, celestial 1.3, wildbloom 1.2.
- **Egg cart:** a special egg in slot 3 with probability 0.6 once unlocked; price = the dearest egg + 25.
- **Mabel's trades:** 8 / 14 / 26 acorns. Errand rewards: 8–20 acorns.
- **Companion after a trip:** happiness +0.15, trust +0.05.
