class_name CreatureMind
extends RefCounted
## Personality (inherent, fixed at hatching) and learned behaviour (grows
## with training and routine), plus the weighted choices the creature makes.
## Learned behaviour makes any personality more cooperative, but the trait
## keeps showing: a well-trained mischievous creature still pulls the odd
## prank, just far less often.

const TRAITS := ["playful", "lazy", "mischievous", "timid"]
const SKILLS := ["come", "stay", "bed", "bowl", "wait", "groom", "toilet"]
const SKILL_LABELS := {"come": "Comes when called", "stay": "Stays", "bed": "Sleeps in bed", "bowl": "Eats from bowl", "wait": "Waits for food", "groom": "Enjoys grooming", "toilet": "Uses the potty patch"}

var trait_name := "playful"
## Trait strengths 0..1 (the main trait is strong, the others mild).
var play_drive := 0.3
var laziness := 0.3
var mischief := 0.3
var timidity := 0.3
var skills := {}
var rng := RandomNumberGenerator.new()


var _ignored := {}


func _init(trait_choice := "", seed_value := -1) -> void:
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	trait_name = trait_choice if trait_choice in TRAITS else TRAITS[rng.randi() % TRAITS.size()]
	play_drive = rng.randf_range(0.15, 0.4)
	laziness = rng.randf_range(0.15, 0.4)
	mischief = rng.randf_range(0.15, 0.4)
	timidity = rng.randf_range(0.1, 0.35)
	match trait_name:
		"playful":
			play_drive = 0.9
		"lazy":
			laziness = 0.9
		"mischievous":
			mischief = 0.9
		"timid":
			timidity = 0.9
	for s in SKILLS:
		skills[s] = Balance.SKILL_START


func skill(s: String) -> float:
	return float(skills.get(s, 0.0))


func set_skill(s: String, v: float) -> void:
	skills[s] = clampf(v, 0.0, 1.0)


func set_all_skills(v: float) -> void:
	for s in SKILLS:
		set_skill(s, v)


func reinforce(s: String, amount: float) -> void:
	set_skill(s, skill(s) + amount * (1.0 - skill(s) * 0.5))


## Overall learned behaviour, 0..1.
func manners() -> float:
	var t := 0.0
	for s in SKILLS:
		t += skill(s)
	return t / SKILLS.size()


## Chance to follow a command, from the matching skill, trust and trait.
## Patience pays: every ignored command makes the next one a little more
## likely (so an untrained creature can still be trained).
func obey_chance(s: String, trust: float, happy: float) -> float:
	var c := 0.26 + 0.6 * skill(s) + 0.25 * (trust - 0.4) + 0.1 * (happy - 0.5)
	c += minf(0.3, 0.1 * float(_ignored.get(s, 0)))
	c -= mischief * 0.12 + (laziness * 0.12 if s != "bed" else -laziness * 0.1)
	if s == "come":
		c -= timidity * 0.08 * (1.0 - trust)
	return clampf(c, 0.08, 0.97)


func note_command(s: String, obeyed: bool) -> void:
	_ignored[s] = 0 if obeyed else int(_ignored.get(s, 0)) + 1


func roll(chance: float) -> bool:
	return rng.randf() < chance


## Chance of choosing a prank over sensible behaviour right now.
func misbehave_chance(happy: float, trust: float) -> float:
	var c := (1.0 - manners()) * 0.45 + mischief * 0.18 + (0.15 if happy < 0.3 else 0.0) - trust * 0.1
	return clampf(c, 0.02, 0.8)


## Picks a prank, weighted by trait and situation. ctx keys: hungry,
## ripe_veg (bool), knockables (bool), tired, lonely.
func choose_prank(ctx: Dictionary) -> String:
	var w := {
		"steal_veg": (0.4 + mischief) * (1.5 if ctx.get("hungry", false) else 0.3) * (1.0 if ctx.get("ripe_veg", false) else 0.0),
		"knock_over": (0.2 + mischief + play_drive * 0.4) * (1.0 if ctx.get("knockables", false) else 0.0),
		"odd_nap": (0.1 + laziness) * (1.5 if ctx.get("tired", false) else 0.2),
		"whine": (0.15 + timidity) * (1.6 if ctx.get("lonely", false) else 0.4),
		"zoomies": 0.15 + play_drive * 0.5,
	}
	return weighted_pick(w)


func weighted_pick(w: Dictionary) -> String:
	var total := 0.0
	for k in w:
		total += maxf(0.0, float(w[k]))
	if total <= 0.0:
		return ""
	var r := rng.randf() * total
	for k in w:
		r -= maxf(0.0, float(w[k]))
		if r <= 0.0:
			return k
	return w.keys()[-1]


func describe_trait() -> String:
	return trait_name.capitalize()
