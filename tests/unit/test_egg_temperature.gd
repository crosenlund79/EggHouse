extends "res://tests/test_case.gd"

const HEAT := {"kind": EggTemperature.Kind.HEAT, "target": 38.0, "rate": 0.05, "name": "Greenhouse"}
const COOL := {"kind": EggTemperature.Kind.COOL, "target": 1.0, "rate": 0.05, "name": "Ice bath"}
const NEST := {"kind": EggTemperature.Kind.INSULATE, "factor": 0.1, "name": "Nest"}


func _run(t: EggTemperature, seconds: float, zones: Array) -> void:
	for i in int(seconds * 60.0):
		t.step(1.0 / 60.0, zones)


func test_starts_at_ambient_and_stays_there_outside() -> void:
	var t := EggTemperature.new()
	_run(t, 30.0, [])
	check_near(t.temperature, EggTemperature.AMBIENT, 0.001, "open air keeps ambient")
	check(t.influence == "", "no influence outside")


func test_heat_station_warms_towards_target() -> void:
	var t := EggTemperature.new()
	_run(t, 20.0, [HEAT])
	# exact solution of the exponential approach
	var expected := 38.0 + (18.0 - 38.0) * exp(-0.05 * 20.0)
	check_near(t.temperature, expected, 0.05, "greenhouse follows exponential approach")
	check(t.trend > 0.0, "trend is positive while warming")
	check(t.influence == "Greenhouse", "influence names the station")
	_run(t, 600.0, [HEAT])
	check(t.temperature <= 38.0 + 1e-4, "never overshoots the station target")


func test_cool_station_chills_towards_target() -> void:
	var t := EggTemperature.new()
	_run(t, 20.0, [COOL])
	check(t.temperature < 10.0, "ice bath cools quickly (got %.2f)" % t.temperature)
	check(t.trend < 0.0, "trend is negative while cooling")
	_run(t, 600.0, [COOL])
	check(t.temperature >= 1.0 - 1e-4, "never undershoots the station target")


func test_open_air_drifts_back_to_ambient() -> void:
	var t := EggTemperature.new()
	t.temperature = 34.0
	_run(t, 60.0, [])
	check(t.temperature < 34.0 and t.temperature > 18.0, "drifts down slowly (got %.2f)" % t.temperature)
	t.temperature = 2.0
	_run(t, 60.0, [])
	check(t.temperature > 2.0 and t.temperature < 18.0, "drifts up slowly (got %.2f)" % t.temperature)


func test_insulation_preserves_warmth_and_cold() -> void:
	var open_air := EggTemperature.new()
	var nested := EggTemperature.new()
	open_air.temperature = 34.0
	nested.temperature = 34.0
	_run(open_air, 60.0, [])
	_run(nested, 60.0, [NEST])
	check(nested.temperature > open_air.temperature + 5.0, "nest keeps a warm egg warm")
	check_near(34.0 - nested.temperature, (34.0 - open_air.temperature) * 0.1, 0.4, "nest slows exchange by its factor")
	var cold := EggTemperature.new()
	cold.temperature = 3.0
	_run(cold, 60.0, [NEST])
	check(cold.temperature < 5.0, "nest also keeps a cold egg cold")


func test_insulation_also_slows_station_exchange() -> void:
	var plain := EggTemperature.new()
	var both := EggTemperature.new()
	_run(plain, 10.0, [HEAT])
	_run(both, 10.0, [HEAT, NEST])
	check(both.temperature < plain.temperature, "insulated egg warms more slowly")
	check(both.influence.contains("Greenhouse") and both.influence.contains("Nest"), "influence lists both")


func test_overlapping_stations_average_targets() -> void:
	var t := EggTemperature.new()
	_run(t, 2000.0, [HEAT, COOL])
	check_near(t.temperature, (38.0 + 1.0) * 0.5, 0.1, "averaged target")


func test_zero_delta_is_a_no_op() -> void:
	var t := EggTemperature.new()
	t.step(0.0, [HEAT])
	check_near(t.temperature, 18.0, 1e-6, "no change for zero delta")


func test_comfort_labels() -> void:
	var t := EggTemperature.new()
	var cases := {2.0: "Icy", 10.0: "Chilly", 18.0: "Mild", 28.0: "Warm", 36.0: "Toasty"}
	for temp: float in cases:
		t.temperature = temp
		check(t.comfort_label() == cases[temp], "%.0f °C is %s" % [temp, cases[temp]])
