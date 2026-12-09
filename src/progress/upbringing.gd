class_name Upbringing
extends RefCounted
## Score for one egg-to-farewell life cycle (0..100). Pure data; the life
## cycle feeds it, the summary panel reads `breakdown()`.

const WEIGHTS := {"incubation": 0.15, "wellbeing": 0.25, "happiness": 0.15, "trust": 0.15, "manners": 0.15, "growth": 0.15}
const LABELS := {"incubation": "Care while incubating", "wellbeing": "Health & nurturing", "happiness": "Happiness", "trust": "Trust", "manners": "Learned behaviour", "growth": "Growth & maturity"}

var factors := {"incubation": 0.0, "wellbeing": 0.0, "happiness": 0.0, "trust": 0.0, "manners": 0.0, "growth": 0.0}
var falls := []  # [{"who": "egg"/"player", "penalty": int}]
var started_msec := 0


func record_fall(who: String) -> int:
	var p := Balance.FALL_PENALTY_EGG if who == "egg" else Balance.FALL_PENALTY_PLAYER
	falls.append({"who": who, "penalty": p})
	return p


func fall_penalty() -> int:
	var t := 0
	for f in falls:
		t += int(f["penalty"])
	return t


func set_factor(key: String, value: float) -> void:
	factors[key] = clampf(value, 0.0, 1.0)


func base_score() -> float:
	var s := 0.0
	for k in WEIGHTS:
		s += float(factors.get(k, 0.0)) * float(WEIGHTS[k]) * 100.0
	return s


func total() -> int:
	return clampi(int(round(base_score())) - fall_penalty(), 0, 100)


## 1..5 stars for the summary.
func stars() -> int:
	return clampi(int(ceil(total() / 20.0)), 1, 5)


func breakdown() -> Array:
	var out := []
	for k in WEIGHTS:
		out.append({"key": k, "label": LABELS[k], "value": float(factors.get(k, 0.0)), "points": int(round(float(factors.get(k, 0.0)) * float(WEIGHTS[k]) * 100.0))})
	return out


func to_dict() -> Dictionary:
	return {"factors": factors.duplicate(), "falls": falls.duplicate(true)}


func from_dict(d: Dictionary) -> void:
	var f: Dictionary = d.get("factors", {})
	for k: String in f:
		factors[k] = float(f[k])
	falls = (d.get("falls", []) as Array).duplicate(true)
