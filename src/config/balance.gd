class_name Balance
extends RefCounted
## Provisional balancing values for Milestone 002, collected in one place so
## they can be tuned after playtesting (see docs/BALANCE.md). Durations are
## in game seconds; the developer time multiplier scales all simulation.

## Developer time multiplier (1 = normal). Affects incubation, needs,
## growth, plants and digestion, not physics or animation speed.
static var time_scale := 1.0

# --- Incubation ---------------------------------------------------------
const INCUBATION_SECONDS := 420.0      # at ideal conditions (factor 1.0)
const EGG_IDEAL_MIN := 27.0             # °C
const EGG_IDEAL_MAX := 35.0
const EGG_STALL_COLD := 14.0            # at/below: development pauses
const EGG_STALL_HOT := 43.0             # at/above: development pauses
const EGG_NUTRITION_SECONDS := 300.0    # full -> empty
const EGG_NUTRITION_MIN_FACTOR := 0.35  # development speed when unfed
const EGG_COMFORT_TAU := 25.0           # seconds to approach comfort target
const EGG_CARE_TAU := 120.0             # long-term care average window

# --- Creature needs (seconds from full to empty for a hatchling) --------
const HUNGER_SECONDS := 420.0
const THIRST_SECONDS := 400.0
const REST_SECONDS := 380.0             # awake time before exhausted
const REST_RECOVER_SECONDS := 70.0      # asleep: empty -> full
const CLEAN_SECONDS := 700.0
const TRUST_DECAY_SECONDS := 1800.0
const HAPPY_TAU := 40.0
const NEED_LOW := 0.35                  # below: the creature acts on it
const NEED_CRITICAL := 0.15

# --- Food values (fraction of the hunger bar for a hatchling) -----------
const RAW_VEG_VALUE := 0.35
const MEAL_SIMPLE := 0.5
const MEAL_HEARTY := 0.7
const MEAL_GARDEN := 0.85
const FAVOURITE_BONUS_HAPPY := 0.15
const EGG_RAW_VEG_NUTRITION := 0.3
const EGG_MEAL_NUTRITION := 0.6
const TROUGH_POUR := 0.5                 # one bucket use fills half a trough
const DIGEST_SECONDS := 75.0             # after a meal until a dropping

# --- Growth -------------------------------------------------------------
const GROWTH_SECONDS := 1500.0          # 0 -> 1 at wellbeing 1.0
const STAGE_JUVENILE := 0.2
const STAGE_ADULT := 0.5
const STAGE_FULL := 0.82
const HEIGHT_HATCHLING := 0.42           # metres
const HEIGHT_FULL := 4.9                 # metres (taller than the cottage)

# --- Training -----------------------------------------------------------
const REWARD_WINDOW := 7.0
const TRAIN_REWARDED := 0.09
const TRAIN_UNREWARDED := 0.025
const ROUTINE_GAIN := 0.02
const SKILL_START := 0.12

# --- Garden -------------------------------------------------------------
const PLOT_GROW_SECONDS := 150.0
const PLOT_DRY_SECONDS := 160.0
const PLOT_YIELD := 3
const FERTILIZER_BOOST := 1.6
const BUCKET_USES := 3
const COOK_SECONDS := 2.5

# --- Score --------------------------------------------------------------
const FALL_PENALTY_EGG := 5
const FALL_PENALTY_PLAYER := 2
const RANKS := [[0, "Egg-sitter"], [80, "Caretaker"], [200, "Nurturer"], [400, "Beloved Keeper"], [700, "Legendary Keeper"]]


static func scaled(delta: float) -> float:
	return delta * time_scale
