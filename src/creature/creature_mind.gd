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
## M003 individuality: ten facets 0..1, fixed at hatching and independent of
## species. They are never shown as numbers; the keepers discover them from
## reactions (discovered: facet -> what was noticed, for the scrapbook).
const FACETS := ["appetite", "picky", "warmth", "energy", "tidy", "cuddly", "clever", "sleepy", "independent", "mischief"]
var facets := {}
var discovered := {}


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
	_roll_facets()


func _roll_facets() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = rng.seed ^ 0x5EED
	var j := func(a: float) -> float: return r.randf_range(-a, a)
	facets = {
		"appetite": r.randf_range(0.1, 0.9),
		"picky": r.randf_range(0.1, 0.9),
		"warmth": r.randf_range(0.05, 0.95),
		"energy": clampf(0.35 + play_drive * 0.7 - laziness * 0.5 + j.call(0.15), 0.05, 0.95),
		"tidy": r.randf_range(0.1, 0.9),
		"cuddly": clampf(0.3 + timidity * 0.4 + j.call(0.25), 0.05, 0.95),
		"clever": r.randf_range(0.1, 0.9),
		"sleepy": clampf(0.2 + laziness * 0.7 + j.call(0.15), 0.05, 0.95),
		"independent": clampf(0.55 - timidity * 0.5 + j.call(0.3), 0.05, 0.95),
		"mischief": mischief,
	}


func facet(f: String) -> float:
	return float(facets.get(f, 0.5))


## Clever creatures pick up routines and commands faster.
func learn_rate() -> float:
	return lerpf(0.65, 1.45, facet("clever"))


func likes_warm() -> bool:
	return facet("warmth") > 0.62


func likes_cool() -> bool:
	return facet("warmth") < 0.38


## Records a discovered quirk; true the first time.
func discover(f: String, text: String) -> bool:
	if discovered.has(f):
		return false
	discovered[f] = text
	return true


## Short phrases for the strongest facets (scrapbook personality line).
func personality_words(limit := 3) -> Array[String]:
	var lo := {"appetite": "a dainty eater", "picky": "eats anything", "warmth": "loves the cold", "energy": "a calm soul", "tidy": "happily grubby", "cuddly": "aloof", "clever": "a slow learner", "sleepy": "an early riser", "independent": "clingy", "mischief": "well-behaved"}
	var hi := {"appetite": "a big eater", "picky": "a fussy eater", "warmth": "a sun-seeker", "energy": "full of beans", "tidy": "fastidious", "cuddly": "a cuddle-bug", "clever": "quick to learn", "sleepy": "a champion napper", "independent": "independent", "mischief": "a little rascal"}
	var ranked := FACETS.duplicate()
	ranked.sort_custom(func(a: String, b: String) -> bool: return absf(facet(a) - 0.5) > absf(facet(b) - 0.5))
	var out: Array[String] = []
	for f: String in ranked:
		if out.size() >= limit or absf(facet(f) - 0.5) < 0.18:
			break
		out.append(hi[f] if facet(f) > 0.5 else lo[f])
	return out


func skill(s: String) -> float:
	return float(skills.get(s, 0.0))


func set_skill(s: String, v: float) -> void:
	skills[s] = clampf(v, 0.0, 1.0)


func set_all_skills(v: float) -> void:
	for s in SKILLS:
		set_skill(s, v)


func reinforce(s: String, amount: float) -> void:
	set_skill(s, skill(s) + amount * learn_rate() * (1.0 - skill(s) * 0.5))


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
		c -= timidity * 0.08 * (1.0 - trust) + (facet("independent") - 0.5) * 0.12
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
		"steal_tool": (0.15 + mischief * 0.8) * (1.0 if ctx.get("tool", false) else 0.0),
		"dig": (0.1 + mischief * 0.6 + facet("energy") * 0.3) * (1.0 if ctx.get("dig", false) else 0.0),
		"hide_food": (0.1 + mischief * 0.5 + (1.0 - facet("appetite")) * 0.3) * (1.0 if ctx.get("bowl_food", false) else 0.0),
		"block_path": (0.05 + laziness * 0.4) * (0.4 + float(ctx.get("growth", 0.0)) * 1.2),
	}
	w["odd_nap"] = float(w["odd_nap"]) * (1.0 - 0.3 * float(ctx.get("sleep_lvl", 0)))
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
