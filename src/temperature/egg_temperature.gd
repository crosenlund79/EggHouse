class_name EggTemperature
extends RefCounted
## Pure temperature model for one egg. No scene dependencies, so it is easy
## to test and (later) to run authoritatively on a LAN host.
##
## Each step the egg exponentially approaches a target temperature:
##   outside     -> ambient air, slowly
##   heat / cool -> the station's target, at the station's rate
##   insulated   -> the current exchange rate is multiplied by a small factor,
##                  preserving warmth *and* cold.

enum Kind { HEAT, COOL, INSULATE }

const AMBIENT := 18.0
const AMBIENT_RATE := 0.012  # 1/s; ~80 s time constant out in the open air

var temperature := AMBIENT
var ambient := AMBIENT
## Weather: multiplies every exchange rate (wind and frost > 1).
var exchange := 1.0
## Rate of change in degrees per second from the last step (for UI trends).
var trend := 0.0
## Short description of the current influence (e.g. "Greenhouse").
var influence := ""


## zones: Array of Dictionaries {kind, target, rate, factor, name}.
func step(delta: float, zones: Array) -> void:
	if delta <= 0.0:
		return
	var target := ambient
	var rate := AMBIENT_RATE
	var active: Array[String] = []
	var active_count := 0
	var sum_target := 0.0
	var max_rate := 0.0
	var insulation := 1.0
	for z in zones:
		var kind: int = z.get("kind", Kind.HEAT)
		if kind == Kind.INSULATE:
			insulation = minf(insulation, float(z.get("factor", 0.12)))
			active.append(str(z.get("name", "Insulated")))
		else:
			sum_target += float(z.get("target", ambient))
			max_rate = maxf(max_rate, float(z.get("rate", AMBIENT_RATE)))
			active_count += 1
			active.append(str(z.get("name", "Station")))
	if active_count > 0:
		target = sum_target / active_count
		rate = max_rate
	rate *= insulation * exchange
	var before := temperature
	temperature += (target - temperature) * (1.0 - exp(-rate * delta))
	trend = lerpf(trend, (temperature - before) / delta, clampf(delta * 2.0, 0.0, 1.0))
	influence = " + ".join(active)


func comfort_label() -> String:
	if temperature < 5.0:
		return "Icy"
	if temperature < 13.0:
		return "Chilly"
	if temperature < 24.0:
		return "Mild"
	if temperature < 32.0:
		return "Warm"
	return "Toasty"
