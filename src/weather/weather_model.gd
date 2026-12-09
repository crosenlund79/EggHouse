class_name WeatherModel
extends RefCounted
## Pure weather sequence and its gameplay effects (no scene dependencies,
## easy to test, simulated on the LAN host only). The weather changes every
## few minutes of simulated time; each kind has a few simple effects:
##   sun      warms the greenhouse; plants grow a little faster
##   overcast mild and neutral
##   rain     waters the garden beds and tops up the trough; a bit chilly
##   frost    cold air: the egg loses heat faster
##   fog      atmosphere only
##   wind     more heat exchange (the egg warms or cools faster)

const KINDS := ["sun", "overcast", "rain", "frost", "fog", "wind"]
const LABELS := {"sun": "Sunny", "overcast": "Overcast", "rain": "Rain", "frost": "Frost", "fog": "Fog", "wind": "Windy"}
const WEIGHTS := {"sun": 0.28, "overcast": 0.24, "rain": 0.18, "frost": 0.08, "fog": 0.1, "wind": 0.12}
## ambient air (°C), exchange multiplier, greenhouse target bonus (°C) and
## rate multiplier, garden growth multiplier, garden water per second.
const EFFECTS := {
	"sun": {"ambient": 21.0, "exchange": 1.0, "gh_bonus": 3.5, "gh_rate": 1.3, "grow": 1.15, "water": 0.0},
	"overcast": {"ambient": 17.0, "exchange": 1.0, "gh_bonus": 0.0, "gh_rate": 1.0, "grow": 1.0, "water": 0.0},
	"rain": {"ambient": 14.0, "exchange": 1.15, "gh_bonus": -1.0, "gh_rate": 1.0, "grow": 1.0, "water": 1.0 / 30.0},
	"frost": {"ambient": 6.0, "exchange": 1.35, "gh_bonus": -2.5, "gh_rate": 0.9, "grow": 0.7, "water": 0.0},
	"fog": {"ambient": 16.0, "exchange": 1.0, "gh_bonus": 0.0, "gh_rate": 1.0, "grow": 1.0, "water": 0.0},
	"wind": {"ambient": 16.0, "exchange": 1.6, "gh_bonus": -0.5, "gh_rate": 1.0, "grow": 1.0, "water": 0.0},
}

var kind := "sun"
var time_left := 0.0
var rng := RandomNumberGenerator.new()
## Dev override: when set, the weather stays put.
var locked := false


func _init(seed_value := -1) -> void:
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	time_left = rng.randf_range(Balance.WEATHER_MIN_SECONDS, Balance.WEATHER_MAX_SECONDS)


## Advances simulated time; true when the weather changed.
func step(sim: float) -> bool:
	if locked or sim <= 0.0:
		return false
	time_left -= sim
	if time_left > 0.0:
		return false
	set_kind(_pick_next())
	return true


func set_kind(k: String, duration := -1.0) -> void:
	kind = k if k in KINDS else "overcast"
	time_left = duration if duration > 0.0 else rng.randf_range(Balance.WEATHER_MIN_SECONDS, Balance.WEATHER_MAX_SECONDS)


func effect(key: String) -> float:
	return float(EFFECTS.get(kind, EFFECTS["overcast"]).get(key, 0.0))


func label() -> String:
	return LABELS.get(kind, kind.capitalize())


func _pick_next() -> String:
	var total := 0.0
	for k: String in WEIGHTS:
		if k != kind:
			total += float(WEIGHTS[k])
	var r := rng.randf() * total
	for k: String in WEIGHTS:
		if k == kind:
			continue
		r -= float(WEIGHTS[k])
		if r <= 0.0:
			return k
	return "overcast"


func to_dict() -> Dictionary:
	return {"kind": kind, "left": time_left}


func from_dict(d: Dictionary) -> void:
	kind = str(d.get("kind", kind)) if str(d.get("kind", kind)) in KINDS else "overcast"
	time_left = float(d.get("left", time_left))
