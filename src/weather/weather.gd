class_name Weather
extends Node3D
## Dynamic weather for the diorama: blends light, sky, fog and foliage,
## runs a few cheap CPU particle systems (rain, frost glitter, blowing
## leaves) and two ambience loops, and applies the WeatherModel's simple
## gameplay effects. The LAN host decides the weather; the guest mirrors it.
## Light per frame: a handful of lerps; particle counts shrink in Low.

signal changed(kind: String)

const L := preload("res://src/world/layout.gd")
## sun energy, sun colour, ambient energy, fog density, saturation, sky top,
## sky horizon, sway multiplier, frost amount
const LOOKS := {
	"sun": [1.55, Color(1.0, 0.9, 0.74), 0.9, 0.001, 1.18, Color(0.38, 0.62, 0.9), Color(0.95, 0.87, 0.76), 1.0, 0.0],
	"overcast": [0.75, Color(0.88, 0.9, 0.95), 0.95, 0.004, 0.95, Color(0.6, 0.66, 0.72), Color(0.82, 0.82, 0.82), 1.2, 0.0],
	"rain": [0.55, Color(0.8, 0.85, 0.95), 0.8, 0.0045, 0.92, Color(0.48, 0.53, 0.6), Color(0.68, 0.7, 0.74), 1.5, 0.0],
	"frost": [1.1, Color(0.85, 0.92, 1.0), 0.95, 0.003, 0.85, Color(0.6, 0.72, 0.88), Color(0.88, 0.9, 0.95), 0.6, 1.0],
	"fog": [0.7, Color(0.95, 0.92, 0.88), 0.95, 0.016, 0.92, Color(0.75, 0.76, 0.78), Color(0.86, 0.86, 0.86), 0.7, 0.0],
	"wind": [1.2, Color(1.0, 0.93, 0.82), 0.9, 0.0015, 1.08, Color(0.45, 0.64, 0.88), Color(0.92, 0.87, 0.8), 2.6, 0.0],
}
const GRASS_ROOT := Color(0.24, 0.42, 0.16)
const GRASS_TIP := Color(0.70, 0.82, 0.38)
const FROST_ROOT := Color(0.42, 0.5, 0.52)
const FROST_TIP := Color(0.86, 0.92, 0.95)

var model := WeatherModel.new()
var atmosphere: Atmosphere
var resolver: AssetResolver
var life: LifeCycle
var homestead: Homestead
var _look: Array = LOOKS["sun"].duplicate()
var _rain: CPUParticles3D
var _sparkle: CPUParticles3D
var _leaves: CPUParticles3D
var _rain_snd: AudioStreamPlayer
var _wind_snd: AudioStreamPlayer
var _sky: ProceduralSkyMaterial
var _shown := ""


func build(atmo: Atmosphere, res: AssetResolver) -> void:
	name = "Weather"
	atmosphere = atmo
	resolver = res
	_sky = atmo.environment.sky.sky_material as ProceduralSkyMaterial
	var low := GameSettings.is_low()
	_rain = _particles(700 if not low else 220, _streak_mesh(), 1.0)
	_rain.position = Vector3(0, 13.0, 0)
	_rain.emission_box_extents = Vector3(L.ISLAND_A + 2.0, 0.5, L.ISLAND_B + 2.0)
	_rain.direction = Vector3(0.12, -1, 0.05)
	_rain.spread = 2.0
	_rain.initial_velocity_min = 13.0
	_rain.initial_velocity_max = 16.0
	_rain.gravity = Vector3(0, -6.0, 0)
	_rain.lifetime = 1.05
	_sparkle = _particles(140 if not low else 50, _dot_mesh(Color(0.92, 0.97, 1.0, 0.9), 0.06), 4.0)
	_sparkle.position = Vector3(0, 1.6, 0)
	_sparkle.emission_box_extents = Vector3(L.ISLAND_A, 1.4, L.ISLAND_B)
	_sparkle.direction = Vector3(0, 1, 0)
	_sparkle.initial_velocity_min = 0.05
	_sparkle.initial_velocity_max = 0.2
	_sparkle.gravity = Vector3(0, -0.02, 0)
	_sparkle.scale_amount_min = 0.5
	_sparkle.scale_amount_max = 1.2
	_leaves = _particles(60 if not low else 24, _dot_mesh(Color(0.72, 0.6, 0.22, 1.0), 0.12), 5.0)
	_leaves.position = Vector3(-L.ISLAND_A * 0.4, 2.5, 0)
	_leaves.emission_box_extents = Vector3(L.ISLAND_A * 0.7, 1.8, L.ISLAND_B)
	_leaves.direction = Vector3(1, 0.15, 0.25)
	_leaves.spread = 20.0
	_leaves.initial_velocity_min = 3.5
	_leaves.initial_velocity_max = 6.0
	_leaves.gravity = Vector3(0, -0.6, 0)
	_leaves.angular_velocity_min = -220.0
	_leaves.angular_velocity_max = 220.0
	_rain_snd = _loop("weather_rain")
	_wind_snd = _loop("weather_wind")
	NetSync.reg(self, "weather")
	_apply_look(1.0)


func _particles(amount: int, mesh: Mesh, life_s: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life_s
	p.mesh = mesh
	p.local_coords = false
	p.emitting = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.preprocess = 0.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-25, -15, -20), Vector3(50, 30, 40))
	add_child(p)
	return p


func _streak_mesh() -> Mesh:
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 0.6)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.82, 0.88, 1.0, 0.75)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	q.material = m
	return q


func _dot_mesh(col: Color, size: float) -> Mesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	q.material = m
	return q


func _loop(key: String) -> AudioStreamPlayer:
	var a := AudioStreamPlayer.new()
	a.stream = resolver.get_audio(key, true) if resolver else null
	a.volume_db = -80.0
	add_child(a)
	if a.stream:
		a.play()
	return a


# --- control ------------------------------------------------------------------------
## Host / dev: switch now (e.g. from the dev panel).
func set_weather(k: String, lock := false) -> void:
	model.set_kind(k)
	model.locked = lock
	_on_changed()


## Jump straight to the current weather's look (no blend).
func snap() -> void:
	_look = LOOKS.get(model.kind, LOOKS["overcast"]).duplicate()
	_apply_look(1.0)


func label() -> String:
	return model.label()


func _process(delta: float) -> void:
	if Net.simulates() and model.step(Balance.scaled(delta)):
		_on_changed()
	_apply_gameplay(delta)
	_apply_look(clampf(delta / 5.0, 0.0, 1.0))


func _on_changed() -> void:
	changed.emit(model.kind)


## Gameplay effects. Plants, trough and egg are simulated on the host; the
## creature reacts there too. Purely local: nothing here is sent.
func _apply_gameplay(delta: float) -> void:
	GardenPlot.rain_boost = model.effect("grow")
	Creature.weather = model.kind
	if life and life.egg and is_instance_valid(life.egg):
		var t := life.egg.temperature
		t.ambient = model.effect("ambient")
		t.exchange = model.effect("exchange")
	if not Net.simulates() or homestead == null:
		return
	var w := model.effect("water")
	if w > 0.0:
		var sim := Balance.scaled(delta)
		for p in homestead.plots:
			if p.stage == GardenPlot.Stage.GROWING:
				p.moisture = minf(1.0, p.moisture + w * sim)
		if homestead.trough and homestead.trough.level < 1.0:
			homestead.trough.fill(w * sim * 0.15)


## Greenhouse adjustment on top of the upgrade level (called by main).
func adjust_greenhouse(zone: TemperatureZone) -> void:
	zone.target_temperature += model.effect("gh_bonus")
	zone.rate *= model.effect("gh_rate")


func _apply_look(k: float) -> void:
	var want: Array = LOOKS.get(model.kind, LOOKS["overcast"])
	for i in _look.size():
		if _look[i] is Color:
			_look[i] = (_look[i] as Color).lerp(want[i], k)
		else:
			_look[i] = lerpf(float(_look[i]), float(want[i]), k)
	if atmosphere:
		atmosphere.sun.light_energy = _look[0]
		atmosphere.sun.light_color = _look[1]
		atmosphere.environment.ambient_light_energy = _look[2]
		atmosphere.environment.fog_density = _look[3]
		atmosphere.environment.adjustment_saturation = _look[4]
		if _sky:
			_sky.sky_top_color = _look[5]
			_sky.sky_horizon_color = _look[6]
	var sway: float = _look[7]
	var frost: float = _look[8]
	var g := Materials.grass()
	g.set_shader_parameter("sway", 0.09 * sway)
	g.set_shader_parameter("root_color", GRASS_ROOT.lerp(FROST_ROOT, frost))
	g.set_shader_parameter("tip_color", GRASS_TIP.lerp(FROST_TIP, frost))
	Materials.foliage().set_shader_parameter("sway", 0.06 * sway)
	if _shown != model.kind:
		_shown = model.kind
		_rain.emitting = model.kind == "rain"
		_sparkle.emitting = model.kind == "frost"
		_leaves.emitting = model.kind == "wind"
	_fade(_rain_snd, -6.0 if model.kind == "rain" else -80.0, k)
	_fade(_wind_snd, -9.0 if model.kind == "wind" else (-20.0 if model.kind in ["rain", "frost"] else -80.0), k)


func _fade(a: AudioStreamPlayer, target_db: float, k: float) -> void:
	if a.stream == null:
		return
	a.volume_db = lerpf(a.volume_db, target_db, clampf(k * 2.0, 0.0, 1.0))


# --- network + save -----------------------------------------------------------------
func net_state() -> Dictionary:
	return {"k": model.kind}


func net_apply(d: Dictionary) -> void:
	var k := str(d.get("k", model.kind))
	if k != model.kind:
		model.kind = k
		_on_changed()


func save_state() -> Dictionary:
	return model.to_dict()


func load_state(d: Dictionary) -> void:
	model.from_dict(d)
	snap()
	_on_changed()
