# EggHouse — Milestone 003 "Better Together": report

Built on Milestone 002 on branch `claude/busy-hamilton-j8vykd`. All earlier features are kept: incubation, hatching, three species, needs, training, growth, balloon farewell, falls with parachutes, and High/Low graphics.

**Note on the brief:** the brief's text was cut off at "Where actual". It was read as "where actual LAN hardware isn't available, simulate it with local instances". LAN was therefore validated with two or three game instances on one machine, not on two computers.

## What you get

- **Windows build:** `EggHouse-M003-windows.zip`. Unzip it and start a launcher. `README.txt` inside covers controls, LAN and playtest mode.

  | Launcher | What it starts |
  | --- | --- |
  | `EggHouse (High).bat` | Forward+ |
  | `EggHouse (Low).bat` | Compatibility/OpenGL, launched directly |
  | `EggHouse (Playtest).bat` | High + developer panel (F3) + speed keys (F5/F6) |
  | `EggHouse (Low, dev tools).bat` | Low + the same tools |

- **LAN host/join:**
  1. The host opens Esc → Play together → **Open my homestead (host)**.
  2. The guest picks that homestead from the list, or types the host's address and presses **Join**.
  3. Allow the game through the firewall (UDP 47810 game, 47811 discovery).
  4. Command line: `EggHouse.exe -- --host` / `-- --join=<ip>`.
- **Accelerated playtest:**
  - Playtest launcher, then F5/F6 for 1/2/5/10/20×. An orange **Playtest ×N** badge shows while it is active.
  - Only the simulation speeds up (incubation, needs, growth, plants, weather, timers). Walking, the camera and the creature's decisions stay real-time.
  - The F3 panel adds the dev shortcuts (hatch, grow, needs, skills, species, refill, recover tools, +50 acorns, upgrades, weather).
  - In LAN play the host controls the speed.
- **Screenshots:** `screenshots/`
  - 01–02: homestead with all upgrades and without.
  - 03–04: two gardeners on LAN; the HUD with weather, speed badge, purse and LAN status.
  - 05: the egg cart.
  - 06: a scrapbook page.
  - 07: the expression sheet, including the farewell tears.
  - 08: the upgrade board and scrapbook lectern.
  - 10–14: the six weathers (overcast is the default look; see 01).
  - 20–22: Low profile.
- **Design notes and provisional balance values:** `docs/BALANCE.md`, section "Milestone 003".
- **Prioritised playtest checklist:** `tests/README.md`, "Milestone 003".

## What changed

1. **LAN co-op (2 players)**
   - Host-authoritative, on Godot's high-level multiplayer (ENet). Discovery by UDP beacon, or direct IP.
   - The guest sends movement and requests; the host validates them (a double request still gives one bucket).
   - State sync: fast state at 20 Hz; slow state at 5 Hz, sent only when it changes.
   - Per-player camera, colours and prompts. Shared homestead, purse, life cycle and score.
   - Falls: per-player parachute, shared penalty and fee.
   - Drop-out: the host continues, and the guest retries for 90 s without resetting anything.
   - Single player runs the same code with no peer.
2. **Acorns and persistence**
   - Earned at hatching, by a small allowance while the creature is well, and on release (score → acorns).
   - Spent on eggs, upgrades and tool recovery.
   - No soft-lock: the cheapest egg is on credit when broke, fees never go below zero, and tools come back by themselves.
   - The homestead is saved every 30 s, after changes and on quit. Nothing is simulated while closed.
3. **Eight upgrades** at the notice board: greenhouse, bedding, garden, watering, kitchen, playground (3 levels), sleeping, tools. Each level adds a visible prop; the nest roof fades when it would hide the egg.
4. **Egg cart** by the gate: three eggs per cycle (mystery / species named / species and temperament named), one egg or creature at a time.
   - Fixing a pre-existing M002 bug made this work: the egg's species was ignored at hatch.
5. **Individuality:** ten facets per creature, independent of species, discovered through reactions (picky "bleh", shivering, panting, "hmph", self-grooming…). Discovered quirks go into the scrapbook.
6. **Behaviour versus mischief**
   - Trained creatures obey, use bowl, bed and potty, wait, enjoy grooming, play with toys and **help**: carry food to the bowl or pantry, return stray tools.
   - Untrained ones steal tools and veg, dig beds, hide food, knock things over, block paths, nap oddly, whine, ignore commands and fake sleep.
   - Pranks have a cooldown so they stay funny, and the effects grow with size.
7. **Activities:** playground toys used on its own (post, tunnel, swing); the pantry for stockpiling during incubation; the garden comfortably feeds an adult.
8. **Weather:** sun, overcast, rain, frost, fog, wind.
   - Each has its own light, particles and sound.
   - Each affects egg cooling, the greenhouse and the garden; rain waters beds and the trough.
   - Fewer particles in Low.
9. **Scrapbook** at the lectern by the cottage door: rename the current creature (also from a LAN guest); one page per released creature with a live portrait and its story.
10. **Expressions:**
    - New brows; mischief, disgust and surprise faces wired to pranks, disliked food, aloofness and stage-ups.
    - Farewell: a heart, a close-up final look, tears and whimper, and every gardener waves.
    - Species shapes are unchanged.
11. **Playtest mode:** 1/2/5/10/20×, simulation only, host-controlled, with a badge.
12. **UX:**
    - Costs are shown in every prompt and on the cart tags.
    - New "Holding: …" HUD line.
    - Status pills for weather, purse, speed and LAN.
    - Few, local-only toasts.
13. **Audio:** ten new sounds (weather loops, toys, purchase, upgrade, page turn, mischief, learned). Missing files fall back silently.

## Tests

All were run on Linux, headless, Godot 4.7.2, on the final code.

| Check | Result |
| --- | --- |
| Unit and integration tests (`tests/run_tests.gd`) | **58 passed, 0 failed.** New: `test_economy.gd` (6), `test_weather_personality.gd` (9). |
| LAN bots: host + guest + reconnecting guest on loopback | **32/32 PASS.** Join, colours, movement, host-validated pickups, no duplicates, shared acorns, weather and speed, guest can't change speed, rename from guest, hatch mirrored, shared fall penalty, disconnect keeps the cycle, rejoin. |
| Save bot (write, then verify in a new process) | **13/13 PASS.** Acorns, upgrades, pantry, garden, creature, growth, needs, training, name, quirks, weather, scrapbook, no duplicate egg. |
| Lifecycle bot (one full cycle at 3×) | **All PASS.** Falls, incubation, hatch, all nine care activities, fully grown, manners improved, farewell, summary, cart opens, next egg bought (58 → 40 acorns). |
| Autoplay bot (egg physics through every station) | **11/11.** |
| Rendering | Every weather in High and Low, upgrades, cart, scrapbook, HUD and LAN (two gardeners) checked by screenshot (Mesa software renderer). |

## Not validated

- LAN between two physical Windows computers: firewall prompts, real routers, Wi-Fi latency.
- The Windows `.exe` was exported on Linux and not started on Windows.
- Real-GPU look and performance.
- A rendered lifecycle run with creature-stage screenshots: far too slow on the software renderer. The life-stage screenshots in `deliverables/milestone-002/` remain representative; the creature models only gained brows.
- A human playtest of pacing, fun and readability.

## Known limitations

- **Placeholder audio:** the M003 sounds are Python-synthesised; the ElevenLabs key's quota was used up.
- **Needs pacing for one bot:** with one bot doing chores one at a time, an adult's hunger and cleanliness sit near zero late in the cycle. Real players, especially two, should cope, but solo pacing needs a playtest.
- **LAN limits:** two players only, on the same network; no host migration. A guest sees the host's homestead; its own save is untouched.
- **Personality facets** are derived from the creature's seed on load, not saved, so changing the formulas later would reshape existing saved creatures.
- **Minor:** the Snootle's brows float slightly in its "happy" pose; cart price tags are small from far away (the prompt repeats the details).
- Everything is recorded in `docs/BACKLOG.md`.
