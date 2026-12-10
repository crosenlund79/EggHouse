# Design decisions and provisional balancing (Milestones 002, 003 and 004)

Every number below is a **first guess**, chosen so one full egg-to-farewell cycle lasts roughly **35–50 minutes** of attentive play. All tunables live in one file, `src/config/balance.gd` (`Balance`). Change them there; the tests read the same constants.

## Loop

Acquire → Incubate → Hatch → Nurture → Train → Grow → Release → Acquire. Only one egg or creature exists at a time.

`LifeCycle` (`src/lifecycle/`) owns the phases: `egg → hatching → creature → farewell → summary → egg`. A new egg always arrives by parachute, from the summary panel's "Find another mysterious egg" button.

## Graphics profiles

| Profile | Renderer | Differences |
| --- | --- | --- |
| **High** | Forward+ (Vulkan/D3D12) | Soft shadows (4096 atlas, quality 2), half-size SSAO, glow, tilt-shift DOF, MSAA 4×, FXAA |
| **Low** | Compatibility (OpenGL 3) | Hard orthogonal shadows (2048), no SSAO/DOF, weaker glow, 45 % grass, 60 % flowers and scatter, 40 % particles, simple water, no light shafts, no omni-light shadows |

- **Why:** a renderer can only be chosen at start-up. The Settings menu therefore writes `override.cfg` next to the game. Godot reads that file before the renderer starts, so the choice applies after **"Restart now"**.
- **Direct launch:** the launch scripts (`EggHouse (High).bat`, `EggHouse (Low).bat`) pass `--rendering-method`. That always wins over the saved choice, so Low never needs High to start first.
- **Launch guard:** if a High start crashes before it has rendered for 6 s, the next normal launch switches to Low on its own. A note in Settings explains what happened.
- **MSAA:** stays in `project.godot` at 4×. Setting 2× at runtime made the Forward+ DOF blur the whole screen (seen on Mesa; cause not investigated further).

## Egg handling

`src/egg/egg.gd`

| Value | Number | What it does |
| --- | --- | --- |
| `PUSH_SPEED` | 1.6 m/s | Target rolling speed |
| `ALONG_GAIN` | 6 | Speed controller towards the push direction |
| `SIDE_GAIN` | 10 | Cancels sideways drift |
| `BRAKE` | 2.6 | Stops quickly once nobody pushes |
| `MAX_PUSH_FORCE` | 15 × mass | Keeps the egg feeling heavy |

- **Entrance funnel:** within 2.6 m in front of a station entrance (`L.EGG_GUIDES`), the egg is steered towards the doorway; it glances off posts instead of sticking.
- **Station settling:** a slow egg inside a station is pulled gently to the station centre (`REST_PULL` 4, `REST_RADIUS` 1.25 m).
- **R (recall):** still brings the egg back to the plaza.

## Falling

- **No invisible walls:** the terrain boundary collider was removed.
- **Detection:** a fall counts when a body is below y = −1.4 outside the island edge. `FallRecovery` (`src/recovery/`) then runs one sequence:
  1. Tumble 1.8 s (cartoon whistle, spinning).
  2. Parachute drop from 7 m onto a safe spot.
  3. Landing.
- **Same code for everyone:** the egg and the gardener use it, so a second LAN player would too.
- **Penalty:** recorded **once per incident**: egg −5, gardener −2 upbringing points (`FALL_PENALTY_*`).
- **Never punishing beyond that:** the egg is never damaged and incubation progress is kept.

## Incubation

`src/incubation/incubation.gd`, a pure model.

**Speed** = `temperature × nutrition × comfort × care`. Progress never goes backwards, so neglect only costs time.

**Base time:** `INCUBATION_SECONDS` = 420 s at ideal conditions; about 7–12 min in practice.

**Factors:**

| Factor | Rule |
| --- | --- |
| Temperature | Full speed at 27–35 °C. Slower outside that band. Paused at ≤ 14 °C or ≥ 43 °C. |
| Nutrition | Drains in 300 s. A raw vegetable gives +0.3, a cooked meal +0.6 ("Tuck … against the shell"). Never drops speed below 35 %. |
| Comfort | Target 0.4, +0.4 in the nest, +0.15 when someone is within 4 m, −0.2 when wet and cold. Approaches the target with τ = 25 s. |
| Care | Long average (τ = 120 s) of the three. Adds up to +15 % and feeds the upbringing score. |

- **HUD:** shows progress, an ETA ("hatching in about N min", smoothed) and the limiting reason ("too cold", "hungry", …).
- **Escalating life signs:**

  | Progress | Signs (every 17 s at the start → every 4.5 s near the end) |
  | --- | --- |
  | 0–25 % | Wobbles, murmurs, the odd coo |
  | > 25 % | + knocks and taps from inside |
  | > 55 % | + rocking and little hops |
  | > 80 % | Cracks spread across the shell shader |
  | > 85 % | + crackle bursts |

- **Hatching:** shake → burst of shell shards and confetti, light flash and fanfare. The creature appears wearing a shell cap and is named and introduced.
- **Species:** stays hidden until the hatch. The dev panel can pick the next one.

## Creatures

`src/creature/`

**Species** (`species.gd`; three original designs):

| Species | Look | Gait | Appetite and speed |
| --- | --- | --- | --- |
| **Fluffle** | Feather puff with tiny wings | Hop | Sleepy (rest × 1.15), fast |
| **Snootle** | Wiggly lizard with a trumpet nose | Waddle | Thirsty (× 1.3) |
| **Moomph** | Mossy flower-topped mound | Stomp | Hungry (× 1.3), slow |

**Personality** (`creature_mind.gd`): independent of species, rolled per egg. Playful / lazy / mischievous / timid. The main trait sets its drive to 0.9; the other drives are random between 0.15 and 0.4.

**Needs** (`creature_needs.gd`): hunger, thirst, rest, cleanliness, happiness, trust (0..1). Nothing kills or permanently harms the creature; low needs only make it sad, slower to grow and naughtier.

| Need | Rule |
| --- | --- |
| Hunger | Full → empty in 420 s, sped up by a size factor `0.7 + 0.8·growth` (a full-grown creature eats 2.1× a hatchling) |
| Thirst | 400 s, with the same size factor |
| Rest | 380 s awake; refills in 70 s asleep |
| Cleanliness | 700 s; droppings and odd naps make it dirtier |
| Happiness | Eases towards the overall wellbeing (τ = 40 s); petting, play and favourite food cheer it |
| Trust | Grows with petting, rewards, grooming and every meal (+0.015); decays very slowly (1800 s) |
| Thresholds | Acts on a need below 0.35; critical below 0.15 |

**Food values** (share of a hatchling's hunger bar):

| Food | Value |
| --- | --- |
| Raw veg | 0.35 |
| Simple meal (1 ingredient) | 0.5 |
| Hearty meal (2 of a kind) | 0.7 |
| Garden meal (2 different) | 0.85 |

- Each creature has a favourite vegetable, which gives an extra happiness bonus.
- A meal produces a dropping 75 s later.

**Behaviour:** a weighted state machine (`creature.gd::_decide`).

1. Urgent needs come first: potty → bed → (prank roll) → thirst/trough → hunger/bowl.
2. Otherwise a weighted pick: wander, sit, visit the player, play with the ball, sniff.

| Pranks | Rule |
| --- | --- |
| Chance | `(1 − manners)·0.45 + mischief·0.18 (+0.15 if unhappy) − trust·0.1`, clamped to 0.02–0.8 (`misbehave_chance`) |
| Choice | Weighted by trait and situation |
| Types | Steal a ripe vegetable, knock over a pot/can/churn/lantern, nap in an odd place (on the well, in the trough, under the bell…), whine, zoomies |
| Snatching | An untrained creature also snatches food from the gardener's hands |

## Learned behaviour

`creature_mind.gd`

**Skills:** come, stay, bed, bowl, wait, groom, toilet. Each starts at 0.12. "Manners" is their average.

**How a skill improves:**
- **Reward window:** obeying a command or doing the right thing opens a 7 s window. A pet (F/Space) or a treat in that window gives +0.09. When the window runs out unrewarded, the gain is +0.025.
- **Routines:** good routines add +0.02 each time. Examples: eating from a served bowl, sleeping in the nest, using the potty patch, waiting while you hold food.

**Command obedience:**
- `0.26 + 0.6·skill + 0.25·(trust − 0.4) + 0.1·(happy − 0.5)`
- minus mischief / laziness / timidity terms
- **Patience:** +0.1 for every command of that kind it ignored in a row (up to +0.3), so even an untrained creature eventually obeys and can be rewarded.
- clamped to 0.08–0.97

**Trained vs untrained:**

| Trained | Untrained |
| --- | --- |
| Comes when called | Ignores commands |
| Eats from the bowl | Steals vegetables |
| Sleeps in bed | Naps oddly |
| Waits for food | Snatches food from your hands |
| Cooperates with grooming | Fidgets |
| Uses the potty patch | Leaves droppings anywhere (bedding gets soiled) |

## Growth

| Item | Rule |
| --- | --- |
| Stages | Hatchling < 0.2 ≤ Juvenile < 0.5 ≤ Adult < 0.82 ≤ Fully grown |
| Rate | `(0.45 + 0.85·wellbeing) / 1500 s` → about 20 min when well cared for, about 55 min when neglected (never stalls) |
| Height | `0.42 + 4.48·growth^1.6` m → from knee-high to 4.9 m (taller than the cottage) |
| Pathfinding | Above 1.7 m it uses a second grid that avoids low overhangs |

- **Food:** bigger creatures eat and drink more.
- **Movement:** stride and step sounds scale with size (small / big footsteps). Above 3.2 m every stomp shakes the camera.
- **Comedy:** a fully grown creature still begs and sits like a baby.

## Release

- **Balloon size:** the basket fits the creature, and the envelope always hangs above the passenger's head.
- **Starting it:** ring the bell at the south edge twice within 6 s, once the creature is Fully grown. It is voluntary; nothing forces it.
- **The farewell:**
  1. The creature walks to the plaza.
  2. A striped balloon descends; its basket is sized to the creature.
  3. The creature hops in, looks back, cries and whimpers. The gardener waves while the farewell music plays.
  4. The balloon burns and drifts up and away, then the creature is removed.

## Upbringing score

`src/progress/`

**Score per life cycle:** 0–100. Weights:

| Factor | Weight |
| --- | --- |
| Incubation care | 15 % |
| Health and nurturing | 25 % |
| Happiness | 15 % |
| Trust | 15 % |
| Learned behaviour | 15 % |
| Growth | 15 % |

- **Penalties:** fall penalties are subtracted from the score.
- **Stars:** `ceil(score / 20)`.
- **Keeper points:** the score is added to lifetime points (`user://progress.cfg`).
- **Ranks:** Egg-sitter 0 → Caretaker 80 → Nurturer 200 → Beloved Keeper 400 → Legendary Keeper 700. Ranks only change the title and, from the second egg on, the egg's shell palette.
- **No economy:** nothing is spent.
- **Keeper's album:** in the main menu; lists past creatures.

## Activities

| Station | Action | Values |
| --- | --- | --- |
| 5 garden beds | Sow → water (bucket) → grow → harvest | Grows in 150 s while moist. Dries after 160 s (one watering is enough), then growth pauses. Fertilising (a scoop of droppings) gives ×1.6. 3 harvests. |
| Well | Draw water with the bucket | 3 uses per bucket (`BUCKET_USES`) |
| Water trough | Pour | Half a trough per use |
| Kitchen | Add ≤ 2 vegetables, cook (2.5 s), take the meal | Meal goes to the bowl, the creature (hand-feeding) or the egg |
| Bowl | Put food in | The creature eats from it when it is hungry and has learned "bowl" |
| Droppings | Scoop | Into the compost or onto a bed as fertiliser. Potty-patch droppings disappear on their own after 150 s. |
| Nest bedding | Get straw from the stack, refresh | Gets dirty from naps and accidents |
| Grooming | Brush, or wash with a full bucket | Cleanliness and trust |
| Ball | Throw (Q/Shift while holding it) | The creature chases it and maybe brings it back |
| Petting | F/Space | Happiness and trust; the reward for training |

## Not done on purpose

These stay out of scope:
- Inventory: you hold one item at a time.
- Crafting and minigames.
- An economy or currency.
- Multiple creatures at once.
- New areas.
- Networking.

`homestead.players` and every interaction take the acting player, so a second local or LAN player can be added later.


---

# Milestone 003 — Better Together

All new tunables are in `src/config/balance.gd` (economy, upgrade costs, playtest speeds, weather durations) or next to the code they tune (weather effects in `src/weather/weather_model.gd`, upgrade effects at each station). Every value is a **first guess** for playtesting.

## LAN co-op (2 players)

- **Authority:** the host simulates everything (egg, creature, plants, purse, weather, timers). The guest sends its movement and requests (use, drop, pet, command, buy, rename); the host checks and applies them.
- **Sync:** fast state (gardeners, egg, creature) at 20 Hz; slow state (stations, purse, weather, scrapbook, speed) at 5 Hz and only when it changes. One-off effects (sounds, emotes, tears) are echoed.
- **Per player:** own camera, own colours (the guest wears different overalls and hat), own prompts, own panels.
- **Shared:** one homestead, one purse, one life cycle, one score.
- **Falls:** each gardener gets their own tumble and parachute; the fall penalty and parachute fee hit the shared score and purse once per incident.
- **Drop-outs:** the host continues and keeps the guest's held item on the ground. The guest retries every 3 s for 90 s, then returns to its own game. The life cycle is never reset.
- **Single player** is unchanged: the same code runs with no peer.
- **Not done:** more than two players, internet play, matchmaking, host migration.

## Acorns (shared currency)

| Source / cost | Amount |
| --- | --- |
| Start purse | 30 |
| Hatching | 6 + up to 6 more for good incubation care |
| Care allowance | 1 every 45 s (simulated) while wellbeing ≥ 0.6 |
| Release | 1 per upbringing point (typically 50–90) |
| Eggs at the cart | 18 (mystery) / 32 (species named) / 50 (species and temperament named) |
| Parachute fee | egg 5, gardener 2 (never more than you have) |
| Tool recovery at the tinker bench | 4, minus 2 per Tools level (minimum 1) |

- **Never soft-lock:** if the purse can't cover the cheapest egg, that egg is on credit (free). Fees never go below zero. Lost tools also come back to the rack on their own after 150 s (75 s / 18 s with Tools upgrades).
- **Persistence:** the homestead is saved every 30 s, after purchases and on quit, as `user://homestead.save` on the host. It stores the purse, upgrades, the egg or creature with its needs, skills and discovered quirks, plants, items, weather and the scrapbook.
- **No simulation while closed:** time stops when the game closes. Loading continues exactly where it stopped.

## Homestead upgrades (notice board by the cottage)

| Upgrade | Costs | Effect per level | Visible as |
| --- | --- | --- | --- |
| Greenhouse | 25, 45 | L1 thermostat: the greenhouse no longer overheats (target 38 → 32.5 °C). L2 sun reflectors: warms about 70 % faster. | Copper stove; reflector dishes |
| Bedding | 20, 40 | Nest insulation 0.12 → 0.08 → 0.05; the bed gets dirty 35 % / 65 % slower | Wool ring; patchwork cushions in the nest |
| Garden | 20, 45 | +1 vegetable per harvest and +25 % growth speed per level | Compost bin; scarecrow and cold frame |
| Watering | 15, 40 | Bucket +2 uses per level. L2: a rain-barrel sprinkler keeps growing beds moist. | Big watering can; rain barrel and sprinklers |
| Kitchen | 20, 40 | Meals +15 % food value, cooking 50 % faster, pantry +3 slots per level | Spice and herb shelf; copper pot |
| Playground | 20, 35, 55 | Scratching post, then tunnel, then swing. The creature plays on its own, and pranks are 20 % rarer. | The toys themselves |
| Sleeping | 20, 40 | Rest recovers 35 % faster in bed per level; more willing to go to bed | Lamp by the nest; little roof over the nest |
| Tools | 15, 35 | Cheaper tool recovery and faster automatic return | Hooks by the rack; lantern post |

## Egg cart

- **Location:** by the gate. It opens once the nest is empty, after the summary.
- **Stock:** three eggs, restocked every cycle (deterministic per cycle, the same for both LAN players).
  - The cheapest is a full mystery.
  - The middle one names its species.
  - The dearest names species and temperament.
  - So acorns buy a choice, not power.
- **Delivery:** the bought egg is rolled home by the gardeners.
- **Limit:** only one egg or creature exists at a time.

## Creature individuality

Ten facets per creature, rolled from its seed and independent of species. Some lean on the main trait (energy, cuddliness, sleepiness, independence, mischief). None is ever shown as a number. Each is **discovered** through a reaction the first time it shows, then listed as a quirk in the scrapbook.

| Facet | How it shows |
| --- | --- |
| Appetite | Hunger drains ×0.8–1.3. Wolfs down meals, or nibbles. |
| Preferred foods | A favourite (eaten with joy) and a disliked vegetable (pulls a face, says "bleh", only half the value) |
| Temperature | Warmth lovers shiver in frost and rain and seek the greenhouse; cool lovers pant in the sun and seek the ice pool, or frolic in frost |
| Energy | Zoomies, play and toy use versus lounging |
| Cleanliness | Clean drains ×0.8–1.25. Grooms itself, or rolls in the mud. Brushing works better on tidy ones. |
| Attention | Trust drains ×0.7–1.4. Cuddly ones adore petting; aloof ones say "hmph" and walk off. |
| Learning | Skill gains ×0.65–1.45 |
| Sleep | Rest drains ×0.85–1.2; naps more and in odder places |
| Independence | Slightly less likely to come when called |
| Mischief | Prank chance and how soon it pranks again |

## Learned behaviour versus mischief

- **Well trained (manners ≥ 0.55):** obeys, eats from the bowl, sleeps in bed, uses the potty patch, waits for food, enjoys grooming, plays with toys on its own. It also **helps**: carries loose food to the bowl or pantry and brings stray tools back to the rack.
- **Poorly trained:** pranks, at most one every 18–40 s (sooner for mischievous creatures):
  - steals tools (and carries them off);
  - eats or digs up garden vegetables;
  - knocks props over;
  - hides food from the bowl;
  - naps in a silly spot;
  - blocks a path;
  - whines for attention;
  - ignores commands, sometimes pretending to sleep.
- **Scaling:** consequences grow with size (a big creature sets a dug bed back further and gets a bigger reaction), but everything is recoverable. Plots can be re-sown, tools return, food can be re-made.

## Weather

| Weather | Air °C | Egg cooling | Greenhouse | Garden | Look and sound |
| --- | --- | --- | --- | --- | --- |
| Sun | 21 | normal | +3.5 °C, 30 % faster | grows 15 % faster | Bright, warm light |
| Overcast | 17 | normal | normal | normal | Soft grey light |
| Rain | 14 | 15 % faster | −1 °C | waters beds and trough | Rain streaks, darker sky, rain loop |
| Frost | 6 | 35 % faster | −2.5 °C, 10 % slower | grows 30 % slower | Frosted grass, sparkles |
| Fog | 16 | normal | normal | normal | Thick fog |
| Wind | 16 | 60 % faster | −0.5 °C | normal | Swaying plants, blowing leaves, wind loop |

- **Duration:** 120–240 simulated seconds per spell; the same weather never repeats twice in a row.
- **Odds:** sun 28 %, overcast 24 %, rain 18 %, fog 10 %, wind 12 %, frost 8 %.
- **Low profile:** fewer particles and no extra post-processing.

## Scrapbook

- **Where:** the lectern by the cottage door.
- **Current creature page:** a live portrait, its name (editable, and the rename is shared in LAN) and the quirks found so far.
- **Released creature pages:** name, species, temperament, portrait, height, age, score and stars, quirks, favourite food, notable events (pranks, helping, toy use, falls), release date.

## Accelerated playtest

- **Speeds:** `Balance.time_scale` ∈ {1, 2, 5, 10, 20}. It scales only simulation deltas (`Balance.scaled`).
- **Not scaled:** creature decisions, walking, physics, animation and the camera run in real time, so nothing bursts or skips. Timers are counted down by scaled time, never skipped.
- **Access:** dev mode only (`--dev`); the host's speed applies to both LAN players.

---

# Milestone 004 — Beyond the Garden

All values are provisional; most live as constants at the top of the named script.

## Travel and the paused homestead (`src/expedition/expedition.gd`)
- Travel starts at the **balloon station** by the greenhouse, or by pressing **M** (map). Both gardeners fly together. The trip begins after a 0.9 s "Off to …" curtain.
- Fly home with the balloon at the landing pad, or by pressing **G** twice within 4 s. Nobody can be stranded: G works anywhere, and falling off a destination edge parachutes you back with no penalty.
- **While away:** the homestead is hidden and its processing, physics and audio are disabled, so nothing ticks, needs don't drop and the egg doesn't cool. No unloaded area is ever simulated. Only one destination is loaded at a time; it is freed on return.
- **Bringing the creature:** only adults (stage ≥ 2) can come. They travel as a "companion" double, while the real creature waits, paused, at home. Afterwards the creature gets happiness +0.15 and trust +0.05.
- A trip can't start during hatching, the farewell or the summary.
- **Quitting mid-trip:** the save holds the bag. On the next start, the bag is unpacked at home.

## Destinations (`src/expedition/destinations.gd`, `dest_*.gd`)

| Place | Unlocked by | Wild species | Critter | Villagers | Special eggs (nest chance per visit) |
| --- | --- | --- | --- | --- | --- |
| Whispering Woods | start | fluffle, snootle | bristlepuff | Professor Fern (botanist), Dr. Pemberton (creature researcher) | wildbloom, sunstone (0.30) |
| Wandering Village | start | moomph | bristlepuff | Mabel (merchant), Grandpa Turnip (elderly gardener), Mr. Curio (collector) | sunstone (0.10) |
| Mushroom Hollow | Pemberton's "Lost Spectacles" | moomph, fluffle | bristlepuff | Old Morel (mushroom collector) | twilight, wildbloom (0.35) |
| Crystal Caverns | Curio's "Bits of the Past" | snootle | lumikin | Opaline (egg specialist) | frostborn, celestial, prismatic (0.55) |

- The first visit to a place adds +0.35 to its egg chance.
- **Discovery spots:**
  - 3–4 handcrafted spots per place. Each gives a fixed find and stays until found.
  - 5 random spots, drawn from that place's pool and reshuffled every visit (`RANDOM_SPOTS`).
- Wildlife each visit: 2–3 wild creatures and 2 critters at the place's wild spots.
- Rolls are made only by the host, from a per-trip seed. The resulting plan is synced to the guest, so both see the same world.

## Finds (`src/expedition/loot.gd`)
- 35 items across eight kinds: seeds, ingredients, toys, decor, tools, minerals, lost belongings, artefacts.
- Rarity weights: common 10, uncommon 4, rare 1.2. "Luck" multiplies the weight by (1 + luck × rarity).
- Rare finds get a light beacon, a big puff and the `rare_find` fanfare. Common finds get the `discovery` jingle.
- Everything goes into one **shared bag**. On return it is unpacked to the homestead's collection, and eggs go to the egg shelf.

## Errands (`src/expedition/quests.gd`)
- 13 errands from 7 villagers, offered one at a time per villager; follow-ups unlock after the first.
- Objectives: bring an item, bring any item of a kind, or befriend wild creatures.
- No timers and no failure.
- Rewards:
  - 8–20 acorns;
  - items (seeds, decor, tools);
  - a special egg (wildbloom, twilight, frostborn or celestial);
  - a new destination;
  - breeding notes;
  - the egg cart may now sell sunstone eggs.
- Mabel's trade costs 8 / 14 / 26 acorns by item rarity (`TRADE_PRICE`). There is one trade per visit.

## Wildlife (`src/expedition/wild_creature.gd`)
- **Behaviour:**
  - A host-side state machine: wander, eat, play, rest and idle.
  - Re-decides every few seconds; no pathfinding (they wander near home).
  - Puppets on the guest.
- **Trust** (0–1):
  - Starts at 0.2, or more if creatures of that species were befriended in this place before (up to 0.65).
  - Standing quietly within 3.4 m: +0.01 × (1.2 − shyness) per second.
  - Gentle greeting: +0.16 × (1.15 − shyness), with a 3 s cooldown per gardener.
  - Snack (berries, honeycomb, truffles and so on, from the bag): +0.3 × (1.2 − shyness/2).
  - Petting a friend: +0.02.
- Approaches gardeners at trust ≥ 0.5. Startles and flees when trust is below 0.32 and a gardener rushes up (speed > 2 m/s).
- Befriended at trust ≥ 0.8.

## Special eggs (`src/egg/special_eggs.gd`, `shaders/egg.gdshader`)

| Egg | Preferred temperature shift | Comfort exponent | Look | Possible creatures |
| --- | --- | --- | --- | --- |
| Sunstone | +4 °C (warm) | 1.0 | golden rays, sparks | fluffle, mossfluff |
| Twilight | −2 °C | 1.6 (needs the nest and company) | violet, star freckles | snootle, flutternoot |
| Frostborn | −9 °C (cool) | 1.0 | icy veins, flakes | snootle, flutternoot |
| Celestial | 0 | 1.3 | pearly, golden constellations | mossfluff, bloomsnoot, flutternoot |
| Wildbloom | +1 °C | 1.2 | leafy green, blossoms, petals | moomph, bloomsnoot, mossfluff |
| Prismatic | 0 | 1.0 | iridescent swirl, rainbow | any of the six |

- **Incubation:** speed uses `temperature_factor(T − shift)`, and the comfort factor is `lerp(0.6, 1, comfort^exponent)`.
- **Look:** every special egg has its own shell pattern and emission, with sparkle particles in both profiles. The OmniLight glow and pulse are High only.
- **Sound:** a soft hum loop, plus a chime and twirl every 10–18 s.
- Eggs never reveal their creature: names and hints never mention the species.
- The egg cart offers a special egg in its last slot with probability 0.6, once errands unlock that kind. Price: the dearest normal egg + 25 acorns.
- **Egg shelf:** holds dormant eggs, at most 6 shown.
  - Waking one swaps it with the current egg, which keeps its progress and goes to the shelf.
  - Waking isn't allowed while a creature is in care.
  - No loss and no duplication: covered by an automated check.

## Crossbreeding and compatibility (`src/creature/breeding.gd`)

| Parents | Hybrid | Favoured places |
| --- | --- | --- |
| Fluffle + Moomph | **Mossfluff** | Mushroom Hollow, Whispering Woods |
| Moomph + Snootle | **Bloomsnoot** | Whispering Woods, Mushroom Hollow |
| Fluffle + Snootle | **Flutternoot** | Wandering Village, Crystal Caverns, Whispering Woods |
| same species | that species | anywhere |

- **Who can breed:** your adult companion (stage ≥ 2) and a befriended wild creature.
  - The pair must be listed above (or the same species).
  - The companion's happiness must be ≥ 0.45 and the wild creature's trust ≥ 0.6.
  - Introduce them with E on the wild creature.
- **Score** (must reach 0.5):
  - Base 0.5.
  - Same personality +0.15. Timid with mischievous −0.15. Playful with lazy −0.05.
  - +(happiness − 0.5) × 0.4 and +(trust − 0.6) × 0.5.
  - Favoured place +0.12; elsewhere −0.15.
  - Warmth preferences more than 0.55 apart: −0.08.
  - Every refusal explains itself kindly.
- **Encounter:** the pair play and celebrate, then a **family egg** appears in the bag (one per trip). It records the breeding notes.
- **Inheritance:**
  - Tint: blended between the parents.
  - Pattern and colour: from one parent, or occasionally new spots or stripes.
  - Glow: 60 % per glowing parent. Horns: 50 % per horned parent.
  - Personality: 40 % parent A, 40 % parent B, 20 % its own.
  - Warm or cool preference and favourite food: from a parent.
- **Surprises:**
  - 12 % of hybrid pairs give a parent's species instead.
  - 10 % of eggs carry a rare variation: glimmering, little-horned or tufted.
- The creature is only revealed at hatching.

## Reunions
- Chance per trip: 0.22. A released creature (a scrapbook page) can appear if its species lives in that place, or if it is a hybrid.
- It shows its name and "remembers you!" with trust 0.92, and can be greeted.
- It counts as befriended, so it can also start a family.
- Reunions are recorded in the scrapbook.

## Homestead integration (`src/activities/expedition_props.gd`, `exotic_bed.gd`)
- **Curiosity bed** (beside the garden): sow found seeds there.
  - Crops: sunroot, glowberry, moonbean, puffcap.
  - Each grows like a garden bed and feeds the creature like other vegetables.
- **Curiosity cabinet:**
  - Fit station improvements from found materials:
    - Geode nest charm: nest comfort target +0.1.
    - Amber egg lamp (2 amber): egg nutrition decays ×0.8.
    - Golden trowel: garden growth ×1.2.
    - Copper kettle: treats cheer twice as much.
  - Play with found toys, share treats, and admire displays.
- **Decor:** found decor appears at 8 fixed spots around the homestead. There is no free placement.

## Scrapbook
- Sections:
  - Raised (the M003 pages).
  - Breeds: 6 species and hybrids plus 2 critters, each with a live portrait.
  - Special eggs.
  - Places.
  - Treasures: all 35 items, by kind.
  - Encounters & reunions: villagers, wild friends, reunions and a journal of the last 60 moments.
- Unknown entries show a silhouette, a "?" sticker or a soft clue, never the answer. Switch tabs with the buttons or Up/Down; turn pages with Left/Right.
