class_name CreatureNeeds
extends RefCounted
## Pure needs model. Every need is 0..1 where 1 is fully satisfied.
## Physical needs (hunger, thirst, rest, clean) drain over time; happiness
## follows how well those are met plus play and affection; trust grows
## with kind interactions and fades very slowly. Nothing is lethal: at
## zero the creature is just miserable and misbehaves more.

const NAMES := ["hunger", "thirst", "rest", "clean", "happy", "trust"]
const LABELS := {"hunger": "Food", "thirst": "Water", "rest": "Rest", "clean": "Clean", "happy": "Happy", "trust": "Trust"}

var hunger := 0.8
var thirst := 0.8
var rest := 0.9
var clean := 0.9
var happy := 0.7
var trust := 0.35
var asleep := false
## Per-species multipliers on drain speed, e.g. {"hunger": 1.2}.
var appetite := {}
## Time-weighted averages for the upbringing score.
var tracked_time := 0.0
var wellbeing_sum := 0.0
var happy_sum := 0.0
var _joy := 0.0  # short-lived boost from play/affection


func get_need(n: String) -> float:
	return float(get(n))


func set_need(n: String, v: float) -> void:
	set(n, clampf(v, 0.0, 1.0))


func add(n: String, v: float) -> void:
	set_need(n, get_need(n) + v)


## growth 0..1: bigger creatures get hungry and thirsty faster.
func step(delta: float, growth: float, ctx: Dictionary = {}) -> void:
	if delta <= 0.0:
		return
	var size := 0.7 + 0.8 * growth
	hunger -= delta / Balance.HUNGER_SECONDS * size * float(appetite.get("hunger", 1.0))
	thirst -= delta / Balance.THIRST_SECONDS * size * float(appetite.get("thirst", 1.0))
	if asleep:
		rest += delta / Balance.REST_RECOVER_SECONDS * float(ctx.get("rest_mul", 1.0))
		thirst += delta / Balance.THIRST_SECONDS * 0.5  # sleep drains thirst more slowly
	else:
		rest -= delta / Balance.REST_SECONDS * float(appetite.get("rest", 1.0)) * (1.6 if ctx.get("playing", false) else 1.0)
	clean -= delta / Balance.CLEAN_SECONDS * float(appetite.get("clean", 1.0)) * (2.0 if ctx.get("playing", false) else 1.0) * (1.5 if ctx.get("mess_nearby", false) else 1.0)
	trust -= delta / Balance.TRUST_DECAY_SECONDS * float(appetite.get("trust", 1.0)) * (0.0 if ctx.get("company", false) else 1.0)
	hunger = clampf(hunger, 0.0, 1.0)
	thirst = clampf(thirst, 0.0, 1.0)
	rest = clampf(rest, 0.0, 1.0)
	clean = clampf(clean, 0.0, 1.0)
	trust = clampf(trust, 0.0, 1.0)
	_joy = maxf(0.0, _joy - delta / 60.0)
	var physical := (hunger + thirst + rest + clean) / 4.0
	var lowest := minf(minf(hunger, thirst), minf(rest, clean))
	var target := clampf(0.15 + physical * 0.7 - (0.25 if lowest < Balance.NEED_CRITICAL else 0.0) + _joy + (0.08 if ctx.get("company", false) else 0.0), 0.0, 1.0)
	happy += (target - happy) * (1.0 - exp(-delta / Balance.HAPPY_TAU))
	happy = clampf(happy, 0.0, 1.0)
	tracked_time += delta
	wellbeing_sum += wellbeing() * delta
	happy_sum += happy * delta


## Play and affection lift happiness right away and for a while after.
func cheer(amount: float) -> void:
	_joy = minf(0.35, _joy + amount * 0.6)
	happy = minf(1.0, happy + amount)


func wellbeing() -> float:
	return (hunger + thirst + rest + clean + happy) / 5.0


## Lowest physical or emotional need below the threshold, or "".
func most_urgent(threshold := Balance.NEED_LOW) -> String:
	var best := ""
	var best_v := threshold
	for n in ["hunger", "thirst", "rest", "clean", "happy"]:
		var v := get_need(n)
		if v < best_v:
			best_v = v
			best = n
	return best


func average_wellbeing() -> float:
	return wellbeing_sum / tracked_time if tracked_time > 0.0 else wellbeing()


func average_happy() -> float:
	return happy_sum / tracked_time if tracked_time > 0.0 else happy


func to_dict() -> Dictionary:
	var d := {}
	for n in NAMES:
		d[n] = get_need(n)
	return d


func to_save() -> Dictionary:
	var d := to_dict()
	d["tracked_time"] = tracked_time
	d["wellbeing_sum"] = wellbeing_sum
	d["happy_sum"] = happy_sum
	return d


func from_save(d: Dictionary) -> void:
	for n in NAMES:
		if d.has(n):
			set_need(n, float(d[n]))
	tracked_time = float(d.get("tracked_time", tracked_time))
	wellbeing_sum = float(d.get("wellbeing_sum", wellbeing_sum))
	happy_sum = float(d.get("happy_sum", happy_sum))
