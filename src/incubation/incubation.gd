class_name Incubation
extends RefCounted
## Pure incubation model for one egg (no scene dependencies; on a LAN host
## this would run authoritatively and replicate `progress` and the meters).
##
## Development speed = base * temperature * nutrition * comfort * care.
##  * temperature: full speed in the ideal band, slower outside it, paused
##    when far too cold or hot.
##  * nutrition:   decays slowly; feeding the egg tops it up. Unfed eggs
##                 develop more slowly but never stop.
##  * comfort:     drifts towards a target set by the nest, attention and
##                 rough handling.
##  * care:        long-running average of the three above ("general
##                 nurturing quality"); good care adds up to +15 %.
## Progress never goes backwards, so brief neglect only costs time.

var progress := 0.0
var nutrition := 0.7
var comfort := 0.55
var care := 0.6
## Current speed multiplier (1.0 = INCUBATION_SECONDS at ideal conditions).
var speed := 0.0
var temp_factor := 0.0
## Smoothed speed for a stable time estimate.
var _smooth_speed := -1.0
## Time-weighted sums for the upbringing score.
var care_time := 0.0
var care_sum := 0.0
## Special eggs (Milestone 004) like it warmer (+) or cooler (-) than usual,
## and some are a little fussier about comfort. Set from the egg's kind.
var shift := 0.0
var comfort_mul := 1.0


static func temperature_factor(t: float) -> float:
	if t <= Balance.EGG_STALL_COLD or t >= Balance.EGG_STALL_HOT:
		return 0.0
	if t < Balance.EGG_IDEAL_MIN:
		return lerpf(0.15, 1.0, smoothstep(Balance.EGG_STALL_COLD, Balance.EGG_IDEAL_MIN, t))
	if t > Balance.EGG_IDEAL_MAX:
		return lerpf(1.0, 0.25, smoothstep(Balance.EGG_IDEAL_MAX, Balance.EGG_STALL_HOT, t))
	return 1.0


## ctx keys (all optional): in_nest, attention (someone nearby), wet.
func step(delta: float, temperature: float, ctx: Dictionary = {}) -> void:
	if delta <= 0.0 or is_complete():
		return
	nutrition = maxf(0.0, nutrition - delta / Balance.EGG_NUTRITION_SECONDS * (0.8 if "amber_lamp" in Collection.fitted else 1.0))
	var target := 0.4
	if ctx.get("in_nest", false):
		target += 0.4 + (0.1 if "nest_crystal" in Collection.fitted else 0.0)
	if ctx.get("attention", false):
		target += 0.15
	if ctx.get("wet", false) and temperature < 15.0:
		target -= 0.2
	target = clampf(target, 0.0, 1.0)
	comfort += (target - comfort) * (1.0 - exp(-delta / Balance.EGG_COMFORT_TAU))
	temp_factor = temperature_factor(temperature - shift)
	var nutrition_factor := lerpf(Balance.EGG_NUTRITION_MIN_FACTOR, 1.0, smoothstep(0.0, 0.35, nutrition))
	var comfort_factor := lerpf(0.6, 1.0, pow(comfort, comfort_mul))
	var quality := (temp_factor + smoothstep(0.0, 0.35, nutrition) + comfort) / 3.0
	care += (quality - care) * (1.0 - exp(-delta / Balance.EGG_CARE_TAU))
	care_time += delta
	care_sum += quality * delta
	speed = temp_factor * nutrition_factor * comfort_factor * (0.85 + 0.3 * care)
	progress = minf(1.0, progress + speed * delta / Balance.INCUBATION_SECONDS)
	if _smooth_speed < 0.0:
		_smooth_speed = speed
	_smooth_speed += (speed - _smooth_speed) * (1.0 - exp(-delta / 8.0))


func feed(amount: float) -> void:
	nutrition = minf(1.0, nutrition + amount)
	comfort = minf(1.0, comfort + 0.05)


## A gentle touch or listening lifts comfort a little.
func soothe(amount := 0.08) -> void:
	comfort = minf(1.0, comfort + amount)


## Bumps and falls upset the egg (never affects progress).
func upset(amount: float) -> void:
	comfort = maxf(0.0, comfort - amount)


func is_complete() -> bool:
	return progress >= 1.0


func is_paused() -> bool:
	return speed < 0.05


## Estimated real seconds left at the current (smoothed) speed, or -1 if
## development is effectively paused.
func eta_seconds() -> float:
	var s := maxf(_smooth_speed, speed * 0.5)
	if s < 0.05 or Balance.time_scale <= 0.0:
		return -1.0
	return (1.0 - progress) * Balance.INCUBATION_SECONDS / s / Balance.time_scale


func average_care() -> float:
	return care_sum / care_time if care_time > 0.0 else care


## Short reason for slow development, for the interface ("" if fine).
func limiting_reason(temp: float) -> String:
	var temperature := temp - shift
	if temperature <= Balance.EGG_STALL_COLD:
		return "too cold to grow"
	if temperature >= Balance.EGG_STALL_HOT:
		return "too hot to grow"
	if temperature < Balance.EGG_IDEAL_MIN - 3.0:
		return "a bit chilly"
	if temperature > Balance.EGG_IDEAL_MAX + 3.0:
		return "a bit too warm"
	if nutrition < 0.15:
		return "hungry"
	if comfort < 0.4:
		return "restless"
	return ""


func to_dict() -> Dictionary:
	return {"progress": progress, "nutrition": nutrition, "comfort": comfort, "care": care, "care_time": care_time, "care_sum": care_sum}


func from_dict(d: Dictionary) -> void:
	progress = float(d.get("progress", progress))
	nutrition = float(d.get("nutrition", nutrition))
	comfort = float(d.get("comfort", comfort))
	care = float(d.get("care", care))
	care_time = float(d.get("care_time", care_time))
	care_sum = float(d.get("care_sum", care_sum))
