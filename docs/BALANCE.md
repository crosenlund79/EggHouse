# Milestone 002 — design decisions and provisional balancing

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
