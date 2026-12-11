class_name Egg
extends RigidBody3D
## The mysterious egg: a heavy, rollable rigid body with assisted pushing,
## a temperature model, an incubation model, shell reactions (frost,
## warmth, wetness, cracks), escalating signs of life and fall recovery.
## Which creature is inside (`species_id`) is never shown before hatching.

signal life_sign(kind: String)
signal recalled
signal fell_off(who: String)
signal back_on_island

const L := preload("res://src/world/layout.gd")
const LENGTH := 1.26
const RADIUS := 0.47
const PUSH_SPEED := 1.6
const ALONG_GAIN := 6.0      # how quickly it reaches push speed
const SIDE_GAIN := 10.0      # how strongly sideways drift is cancelled
const MAX_PUSH_FORCE := 15.0 # x mass
const BRAKE := 2.6           # settles quickly once nobody pushes it
const REST_PULL := 4.0
const REST_RADIUS := 1.25
## Shell colourings unlocked by keeper rank (hue shift of the bands).
const PALETTES := [0.0, 0.33, 0.62, 0.85, 0.12]

var temperature := EggTemperature.new()
var incubation := Incubation.new()
var zones: Array[TemperatureZone] = []
var resolver: AssetResolver
var ice_bath: IceBath
var recovery: FallRecovery
var species_id := ""
## Temperament promised by the egg seller ("" = left to chance).
var trait_id := ""
## People nearby count as attention (comfort). Set by the life cycle.
var attention := false
## 0..1 while hatching: violent shaking and glowing cracks.
var hatch_shake := 0.0
var in_nest := false
var palette_index := 0
## Shell tint and size of this particular egg (egg cart eggs differ a little).
var hue_value := 0.0
## Milestone 004: the kind of special egg ("" = an ordinary mystery egg,
## "bred" = a family egg from an expedition) and the looks it passes on.
var special := ""
var genes := {}
var _special_fx: Node3D
var _special_light: OmniLight3D
var _hum: AudioStreamPlayer3D
var _special_t := 10.0
var shell_scale := 1.0

var _mat: ShaderMaterial
var _mesh: MeshInstance3D
var _wet := 0.0
var _pulse := 0.0
var _life_timer := 8.0
var _push_dir := Vector3.ZERO
var _push_time := 0.0
var _idle_time := 0.0
var _roll_player: AudioStreamPlayer3D
var _voice_player: AudioStreamPlayer3D
var _thud_player: AudioStreamPlayer3D
var _stuck_time := 0.0
var _rng := RandomNumberGenerator.new()
var _poof: GPUParticles3D
var _chute: Parachute


func setup(res: AssetResolver, palette := 0, hue := -1.0, look_scale := 1.0) -> void:
	resolver = res
	palette_index = palette
	hue_value = hue if hue >= 0.0 else PALETTES[clampi(palette, 0, PALETTES.size() - 1)]
	shell_scale = look_scale
	name = "Egg"
	set_meta("net_dynamic", true)
	collision_layer = 4
	collision_mask = 1 | 2 | 32 | 64 | 128
	mass = 45.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.07, 0)
	linear_damp = 0.35
	angular_damp = 1.6
	continuous_cd = true
	can_sleep = true
	contact_monitor = true
	max_contacts_reported = 4
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	pm.bounce = 0.06
	physics_material_override = pm
	_rng.randomize()
	_build_mesh(palette)
	_build_audio()
	_poof = _make_poof()
	add_child(_poof)
	body_entered.connect(_on_body_entered)
	recovery = FallRecovery.new()
	recovery.name = "FallRecovery"
	recovery.who = "egg"
	add_child(recovery)
	recovery.fell.connect(func(w: String) -> void: fell_off.emit(w))
	recovery.recovered.connect(func(_w: String) -> void: back_on_island.emit())


static func profile(rings: int) -> Array:
	var h := LENGTH * 0.5
	var pts := []
	for i in rings + 1:
		var th := PI * float(i) / rings
		var u := -cos(th)
		var r := RADIUS * sin(th) * (1.0 - 0.13 * u)
		pts.append(Vector2(maxf(r, 0.0), u * h))
	return pts


func _build_mesh(palette: int) -> void:
	var k := MeshKit.new()
	k.jitter = 0.0
	k.add_lathe(Transform3D(), profile(28), 36, Color.WHITE)
	_mesh = MeshInstance3D.new()
	_mesh.name = "Shell"
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/egg.gdshader")
	var tex := resolver.get_texture("egg_shell") if resolver else null
	if tex:
		_mat.set_shader_parameter("shell_tex", tex)
	_mat.set_shader_parameter("hue_shift", hue_value)
	_mesh.mesh = k.commit(_mat)
	_mesh.scale = Vector3.ONE * shell_scale
	add_child(_mesh)
	var pts := PackedVector3Array()
	for p: Vector2 in profile(10):
		var segs := 14 if p.x > 0.01 else 1
		for s in segs:
			var a := TAU * s / segs
			pts.push_back(Vector3(cos(a) * p.x, p.y, sin(a) * p.x))
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = shape
	add_child(cs)


func shell_material() -> ShaderMaterial:
	return _mat


## Turns this into a special egg: glowing markings, a pattern, particles,
## a soft hum, and (for some kinds) a different taste in temperature.
func set_special(kind: String, g: Dictionary) -> void:
	special = kind
	genes = g.duplicate(true)
	if kind == "":
		return
	var info := SpecialEggs.info(kind)
	var col := SpecialEggs.glow_of({"egg": kind, "genes": genes})
	var pat := int(info.get("pattern", 0))
	if kind == "bred":
		# family eggs inherit a hint of a parent's markings, never the creature
		pat = {"stripes": 1, "stars": 2, "spots": 5, "swirl": 6}.get(str(genes.get("pattern", "")), 5)
		if col.a <= 0.0:
			col = Color(1.0, 0.85, 0.7)
	var sb: Color = info.get("base", Color(1.0, 0.85, 0.7) if kind == "bred" else Color(1, 1, 1))
	_mat.set_shader_parameter("special_base", Vector3(sb.r, sb.g, sb.b))
	_mat.set_shader_parameter("special_col", Vector3(col.r, col.g, col.b))
	_mat.set_shader_parameter("special_amt", 0.55 if kind == "bred" else 1.0)
	_mat.set_shader_parameter("special_pattern", pat)
	_mat.set_shader_parameter("iridescence", 1.0 if kind == "prismatic" else (0.25 if kind == "celestial" else 0.0))
	incubation.shift = float(info.get("shift", 0.0))
	incubation.comfort_mul = float(info.get("comfort", 1.0))
	_special_fx = Node3D.new()
	_special_fx.name = "SpecialFx"
	add_child(_special_fx)
	var pt := CPUParticles3D.new()
	pt.amount = 14
	pt.lifetime = 2.6
	pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	pt.emission_sphere_radius = RADIUS * 1.05
	pt.direction = Vector3.UP
	pt.spread = 25.0
	pt.gravity = Vector3(0, -0.4 if kind == "frostborn" else 0.35, 0)
	pt.initial_velocity_min = 0.05
	pt.initial_velocity_max = 0.25
	pt.scale_amount_min = 0.4
	pt.scale_amount_max = 1.0
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.09)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = DiscoverySpot._star_texture()
	q.material = m
	pt.mesh = q
	var grad := Gradient.new()
	grad.set_color(0, Color(col.r, col.g, col.b, 0.0))
	grad.add_point(0.2, Color(col.r, col.g, col.b, 0.9))
	grad.set_color(grad.get_point_count() - 1, Color(col.r, col.g, col.b, 0.0))
	pt.color_ramp = grad
	if kind == "prismatic":
		pt.hue_variation_min = -1.0
		pt.hue_variation_max = 1.0
	pt.local_coords = false
	_special_fx.add_child(pt)
	if not GameSettings.is_low():
		_special_light = OmniLight3D.new()
		_special_light.light_color = col
		_special_light.light_energy = 0.8
		_special_light.omni_range = 2.6
		_special_light.shadow_enabled = false
		_special_fx.add_child(_special_light)
	_hum = AudioStreamPlayer3D.new()
	_hum.unit_size = 2.2
	_hum.max_distance = 14.0
	_hum.volume_db = -14.0
	add_child(_hum)
	var hs := resolver.get_audio("egg_glow", true) if resolver else null
	if hs:
		_hum.stream = hs
		_hum.pitch_scale = {"sunstone": 1.0, "twilight": 0.8, "frostborn": 1.25, "celestial": 0.9, "wildbloom": 1.1, "prismatic": 1.15}.get(kind, 1.0)
		_hum.autoplay = true


## Special eggs show off now and then: a little twirl and a chime.
func _special_tick(delta: float) -> void:
	if special == "" or _special_fx == null:
		return
	if _special_light:
		_special_light.light_energy = 0.6 + 0.35 * sin(Time.get_ticks_msec() * 0.0017)
	_special_fx.global_rotation = Vector3.ZERO
	if Net.is_client() or hatch_shake > 0.0:
		return
	_special_t -= delta
	if _special_t <= 0.0:
		_special_t = _rng.randf_range(10.0, 18.0)
		sleeping = false
		apply_torque_impulse(global_basis.y * mass * 0.5 * (1.0 if _rng.randf() < 0.5 else -1.0))
		_pulse = 1.0
		_say("egg_chime", "shimmer")


func _build_audio() -> void:
	_roll_player = AudioStreamPlayer3D.new()
	_roll_player.name = "RollSound"
	_roll_player.unit_size = 6.0
	_roll_player.volume_db = -80.0
	_voice_player = AudioStreamPlayer3D.new()
	_voice_player.name = "Voice"
	_voice_player.unit_size = 5.0
	_thud_player = AudioStreamPlayer3D.new()
	_thud_player.name = "Thud"
	_thud_player.unit_size = 6.0
	for p in [_roll_player, _voice_player, _thud_player]:
		add_child(p)
	if resolver:
		_roll_player.stream = resolver.get_audio("egg_roll", true)
		_thud_player.stream = resolver.get_audio("egg_thud")


func _ready() -> void:
	if _roll_player.stream:
		_roll_player.play()


## Called by a gardener every physics frame while pushing.
func push(dir: Vector3, strength := 1.0) -> void:
	dir.y = 0.0
	if dir.length() < 0.01 or hatch_shake > 0.0:
		return
	_push_dir = dir.normalized() * clampf(strength, 0.0, 1.0)
	_push_time = 0.12
	sleeping = false


func is_pushed() -> bool:
	return _push_time > 0.0


func is_grounded() -> bool:
	return get_contact_count() > 0


func _physics_process(delta: float) -> void:
	if Net.is_client():
		if _chute:
			_chute.global_position = global_position + Vector3(0, RADIUS * 0.6, 0)
		return
	_push_time -= delta
	var on_ground := get_contact_count() > 0
	var v := linear_velocity
	var vh := Vector3(v.x, 0, v.z)
	var falling := recovery.is_busy()
	if _push_time > 0.0 and _push_dir.length() > 0.01 and not falling:
		_idle_time = 0.0
		var dir := assist_direction(global_position, _push_dir.normalized(), get_world_3d().direct_space_state, get_rid())
		var desired := dir * PUSH_SPEED * _push_dir.length()
		var along := dir * vh.dot(dir)
		var side := vh - along
		var force := (desired - along) * mass * ALONG_GAIN - side * mass * SIDE_GAIN
		apply_central_force(force.limit_length(mass * MAX_PUSH_FORCE))
		# encourage a true roll rather than a slide
		var axis := Vector3.UP.cross(dir)
		var target_w := axis * (desired.length() / RADIUS)
		var w_err := target_w - angular_velocity.project(axis)
		apply_torque(w_err * mass * 0.06)
		# keep the long axis across the push direction so it rolls straight
		var a := global_basis.y
		var ah := Vector3(a.x, 0, a.z)
		if ah.length() > 0.5:
			ah = ah.normalized()
			apply_torque(Vector3(0, -ah.dot(dir) * ah.cross(dir).y * mass * 2.2, 0))
	elif on_ground and not falling:
		_idle_time += delta
		# heavy egg: once nobody pushes, it settles instead of coasting on
		if vh.length() < 3.0:
			apply_central_force(-vh * mass * BRAKE)
			angular_velocity *= exp(-delta * 1.8)
		if _idle_time > 0.5:
			_settle_at_station(vh)
	if ice_bath and ice_bath.is_egg_in_water():
		linear_velocity *= exp(-delta * 1.6)
		angular_velocity *= exp(-delta * 1.2)
	if hatch_shake > 0.0:
		apply_torque_impulse(Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.4, 0.4), _rng.randf_range(-1, 1)) * mass * 0.05 * hatch_shake)
	_check_perched(delta)
	if _chute:
		_chute.global_position = global_position + Vector3(0, RADIUS * 0.6, 0)


## Steering help for a pushed egg: funnels it through station entrances
## and lets it glance off posts and walls instead of getting stuck.
static func assist_direction(pos: Vector3, dir: Vector3, space: PhysicsDirectSpaceState3D, self_rid := RID()) -> Vector3:
	var p := Vector2(pos.x, pos.z)
	var d2 := Vector2(dir.x, dir.z)
	for g in L.EGG_GUIDES:
		var gp: Vector2 = g[0]
		var inward: Vector2 = g[1]
		var half: float = g[2]
		var rel := p - gp
		var along := rel.dot(inward)
		if along < -2.6 or along > 1.0 or d2.dot(inward) < 0.5:
			continue
		var lateral := rel - inward * along
		if lateral.length() > half + 1.4:
			continue
		var w := clampf(1.0 - absf(along) / 2.6, 0.0, 1.0) * 1.1
		d2 = (d2 - lateral * w).normalized()
	var out := Vector3(d2.x, 0, d2.y).normalized()
	if space:
		var q := PhysicsRayQueryParameters3D.create(pos, pos + out * (RADIUS + 0.45), 1)
		if self_rid.is_valid():
			q.exclude = [self_rid]
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var n: Vector3 = hit["normal"]
			n.y = 0.0
			if n.length() > 0.5:
				n = n.normalized()
				var head_on := -out.dot(n)
				if head_on > 0.05 and head_on < 0.93:
					var tangent := (out - n * out.dot(n)).normalized()
					out = out.lerp(tangent, 0.75).normalized()
	return out


func _settle_at_station(vh: Vector3) -> void:
	var p := Vector2(global_position.x, global_position.z)
	for s: Vector2 in L.EGG_REST_SPOTS:
		var d := s - p
		if d.length() < REST_RADIUS and d.length() > 0.05:
			apply_central_force(Vector3(d.x, 0, d.y) * mass * REST_PULL - vh * mass * 1.2)


func _check_perched(delta: float) -> void:
	# ended up on top of hay bales or similar: hop back down to a path
	if global_position.y > 1.6 and linear_velocity.length() < 0.05 and not recovery.is_busy():
		_stuck_time += delta
		if _stuck_time > 3.0:
			_stuck_time = 0.0
			teleport_to(FallRecovery.safe_spot(global_position))
	else:
		_stuck_time = 0.0


func _process(delta: float) -> void:
	if Net.is_client():
		_puppet_process(delta)
		return
	var descs := []
	in_nest = false
	for z in zones:
		if is_instance_valid(z) and z.overlaps_body(self):
			descs.append(z.descriptor())
			if z.kind == EggTemperature.Kind.INSULATE:
				in_nest = true
	var sdt := Balance.scaled(delta)
	temperature.step(sdt, descs)
	var t := temperature.temperature
	var in_water := ice_bath != null and ice_bath.is_egg_in_water()
	if not recovery.is_busy():
		incubation.step(sdt, t, {"in_nest": in_nest, "attention": attention, "wet": _wet > 0.5})
	if in_water:
		_wet = 1.0
	else:
		_wet = maxf(0.0, _wet - delta / 25.0)
	var condensation := clampf((10.0 - t) / 10.0, 0.0, 1.0) * 0.4
	_pulse = maxf(0.0, _pulse - delta * 0.6)
	var p := incubation.progress
	_mat.set_shader_parameter("frost", smoothstep(9.0, 1.5, t) * (0.3 if in_water else 0.72))
	_mat.set_shader_parameter("warmth", smoothstep(25.0, 37.0, t))
	_mat.set_shader_parameter("wet", maxf(_wet, condensation))
	_mat.set_shader_parameter("pulse", maxf(_pulse, hatch_shake * 0.8))
	_mat.set_shader_parameter("crack", maxf(smoothstep(0.8, 1.0, p), hatch_shake))
	_mat.set_shader_parameter("crack_glow", hatch_shake)
	var spin := angular_velocity.length()
	var speed := linear_velocity.length()
	var rolling := get_contact_count() > 0 and speed > 0.08
	var target_db := linear_to_db(clampf(speed / 1.6, 0.0, 1.0) * 0.9) if rolling and not in_water else -80.0
	_roll_player.volume_db = lerpf(_roll_player.volume_db, maxf(target_db, -80.0), clampf(delta * 8.0, 0.0, 1.0))
	_roll_player.pitch_scale = clampf(0.75 + spin * 0.08, 0.7, 1.4)
	if hatch_shake <= 0.0:
		_update_life(delta)
	_special_tick(delta)


## Signs of life grow more frequent and lively as hatching approaches.
func _update_life(delta: float) -> void:
	_life_timer -= delta
	if _life_timer > 0.0:
		return
	var p := incubation.progress
	_life_timer = lerpf(17.0, 4.5, pow(p, 1.1)) * _rng.randf_range(0.7, 1.3)
	var w := {"wobble": 0.4, "murmur": 0.35, "coo": 0.2 * p}
	if p > 0.25:
		w["knock"] = 0.35
		w["tap"] = 0.3 + p * 0.4
	if p > 0.55:
		w["rock"] = 0.45
		w["hop"] = 0.3 * p
	if p > 0.85:
		w["crack"] = 0.5
	var kind := _pick(w)
	match kind:
		"wobble":
			_wobble(0.8)
			_say("egg_wobble", kind)
		"murmur":
			_pulse = 1.0
			_say("egg_murmur", kind)
		"coo":
			_pulse = 0.8
			_say("egg_coo", kind)
		"knock":
			_wobble(0.4)
			_say("egg_knock", kind)
		"tap":
			_say("egg_tap", kind)
		"rock":
			_wobble(1.6)
			get_tree().create_timer(0.5).timeout.connect(func() -> void: _wobble(1.4))
			_say("egg_wobble", kind)
		"hop":
			apply_central_impulse(Vector3(0, mass * 1.6, 0))
			_wobble(0.6)
			_say("egg_knock", kind)
		"crack":
			_pulse = 1.0
			_say("hatch_crack", kind)


func _pick(w: Dictionary) -> String:
	var total := 0.0
	for k in w:
		total += float(w[k])
	var r := _rng.randf() * total
	for k in w:
		r -= float(w[k])
		if r <= 0.0:
			return k
	return "wobble"


## Gentle rocking about the long axis, as if something shifted inside.
func _wobble(amount: float) -> void:
	sleeping = false
	var axis := global_basis.y
	var side := 1.0 if _rng.randf() < 0.5 else -1.0
	apply_torque_impulse(axis * side * mass * 0.35 * amount + Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)) * mass * 0.12 * amount)


func _say(sound: String, kind: String) -> void:
	play_sound(sound)
	life_sign.emit(kind)
	NetSync.fx(self, "_say", [sound, kind])


func play_sound(sound: String, pitch := -1.0) -> void:
	if resolver:
		var s := resolver.get_audio(sound)
		if s:
			_voice_player.stream = s
			_voice_player.pitch_scale = pitch if pitch > 0.0 else _rng.randf_range(0.92, 1.08)
			_voice_player.play()


## A gardener presses an ear to the shell: a heartbeat answers, the egg
## feels a little more comfortable.
func listen() -> void:
	_pulse = 1.0
	incubation.soothe(0.1)
	_say("egg_heartbeat", "heartbeat")
	if _rng.randf() < 0.5:
		get_tree().create_timer(1.6).timeout.connect(func() -> void: _wobble(0.4))


## The shell soaks up food placed against it.
func feed(amount: float) -> void:
	incubation.feed(amount)
	_pulse = 1.0
	_say("egg_murmur", "fed")


func _on_body_entered(_body: Node) -> void:
	var impact := linear_velocity.length()
	if impact > 0.9 and _thud_player.stream and not _thud_player.playing:
		_thud_player.volume_db = linear_to_db(clampf(impact / 4.0, 0.15, 1.0))
		_thud_player.pitch_scale = _rng.randf_range(0.9, 1.1)
		_thud_player.play()
	if impact > 2.2:
		incubation.upset(clampf((impact - 2.2) * 0.05, 0.0, 0.15))


# --- falling (FallRecovery parent contract) -------------------------------
func fall_started() -> void:
	incubation.upset(0.3)
	play_sound("fall_whistle", 1.0)


func fall_return(at: Vector3) -> void:
	teleport_to(at, false)
	gravity_scale = 0.12
	linear_damp = 3.0
	if _chute == null:
		_chute = Parachute.make(0.75)
		_chute.top_level = true
		add_child(_chute)
	_chute.global_position = global_position + Vector3(0, RADIUS * 0.6, 0)
	play_sound("parachute", 1.0)


func fall_landed() -> void:
	gravity_scale = 1.0
	linear_damp = 0.35
	if _chute:
		var c := _chute
		_chute = null
		var tw := c.create_tween()
		tw.tween_property(c, "scale", Vector3(1.3, 0.05, 1.3), 0.5)
		tw.tween_callback(c.queue_free)
	_poof.global_position = global_position
	_poof.restart()


func teleport_to(p: Vector3, emit_recalled := true) -> void:
	_poof.global_position = global_position
	_poof.restart()
	var xf := global_transform
	var ground := L.height_at(p.x, p.z)
	xf.origin = Vector3(p.x, maxf(p.y, ground + RADIUS + 0.35), p.z)
	xf.basis = Basis(Vector3.FORWARD, PI * 0.5).rotated(Vector3.UP, _rng.randf() * TAU)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, xf)
	global_transform = xf
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	if emit_recalled:
		recalled.emit()


## Bring the egg back in front of a gardener (keyboard "recall").
func recall_to(front_of: Vector3, facing: Vector3) -> void:
	if recovery.is_busy():
		return
	var p := front_of + facing.normalized() * 1.4
	if L.inside_margin(p.x, p.z) < 1.2 or not _spot_clear(p):
		p = FallRecovery.safe_spot(front_of)
	teleport_to(p)


func _spot_clear(p: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := SphereShape3D.new()
	sh.radius = RADIUS + 0.1
	q.shape = sh
	q.transform = Transform3D(Basis(), Vector3(p.x, L.height_at(p.x, p.z) + RADIUS + 0.4, p.z))
	q.collision_mask = 1
	return space.intersect_shape(q, 1).is_empty()


func _make_poof() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "Poof"
	p.top_level = true
	p.emitting = false
	p.one_shot = true
	p.amount = 24
	p.lifetime = 1.0
	p.explosiveness = 0.9
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.5
	pm.direction = Vector3.UP
	pm.spread = 90.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 1.2
	pm.gravity = Vector3(0, 0.3, 0)
	pm.damping_min = 1.0
	pm.damping_max = 2.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 0.95, 0.9, 0.7))
	ramp.set_color(1, Color(1, 0.95, 0.9, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = ramp
	pm.color_ramp = gt
	p.process_material = pm
	var sphere := SphereMesh.new()
	sphere.radius = 0.15
	sphere.height = 0.3
	sphere.radial_segments = 8
	sphere.rings = 4
	sphere.material = Materials.smoke(Color(1.0, 0.96, 0.9))
	p.draw_pass_1 = sphere
	return p


# --- network mirror -------------------------------------------------------------
var _last_pos := Vector3.ZERO


func net_puppet() -> void:
	if recovery:
		recovery.set_physics_process(false)
	contact_monitor = false


func net_state() -> Dictionary:
	var inc := incubation
	return {
		"t": Net.q(temperature.temperature, 0.1), "tr": Net.q(temperature.trend, 0.05), "in": temperature.influence,
		"p": Net.q(inc.progress, 0.001), "n": Net.q(inc.nutrition, 0.02), "c": Net.q(inc.comfort, 0.02), "ca": Net.q(inc.care, 0.02),
		"s": Net.q(inc.speed, 0.02), "ss": Net.q(maxf(inc._smooth_speed, 0.0), 0.02), "tf": Net.q(inc.temp_factor, 0.05),
		"at": attention, "hs": Net.q(hatch_shake, 0.05), "ne": in_nest, "w": Net.q(_wet, 0.1),
	}


func net_apply(d: Dictionary) -> void:
	temperature.temperature = float(d.get("t", temperature.temperature))
	temperature.trend = float(d.get("tr", 0.0))
	temperature.influence = str(d.get("in", ""))
	incubation.progress = float(d.get("p", 0.0))
	incubation.nutrition = float(d.get("n", 0.5))
	incubation.comfort = float(d.get("c", 0.5))
	incubation.care = float(d.get("ca", 0.5))
	incubation.speed = float(d.get("s", 0.0))
	incubation._smooth_speed = float(d.get("ss", 0.0))
	incubation.temp_factor = float(d.get("tf", 0.0))
	attention = bool(d.get("at", false))
	hatch_shake = float(d.get("hs", 0.0))
	in_nest = bool(d.get("ne", false))
	_wet = float(d.get("w", 0.0))


## Guest: visuals and rolling sound only; the host owns the simulation.
func _puppet_process(delta: float) -> void:
	var t := temperature.temperature
	_pulse = maxf(0.0, _pulse - delta * 0.6)
	var in_water := ice_bath != null and ice_bath.is_egg_in_water()
	var condensation := clampf((10.0 - t) / 10.0, 0.0, 1.0) * 0.4
	var p := incubation.progress
	_mat.set_shader_parameter("frost", smoothstep(9.0, 1.5, t) * (0.3 if in_water else 0.72))
	_mat.set_shader_parameter("warmth", smoothstep(25.0, 37.0, t))
	_mat.set_shader_parameter("wet", maxf(_wet, condensation))
	_mat.set_shader_parameter("pulse", maxf(_pulse, hatch_shake * 0.8))
	_mat.set_shader_parameter("crack", maxf(smoothstep(0.8, 1.0, p), hatch_shake))
	_mat.set_shader_parameter("crack_glow", hatch_shake)
	var speed := global_position.distance_to(_last_pos) / maxf(delta, 0.001)
	_last_pos = global_position
	var target_db := linear_to_db(clampf(speed / 1.6, 0.0, 1.0) * 0.9) if speed > 0.08 and not in_water else -80.0
	_roll_player.volume_db = lerpf(_roll_player.volume_db, maxf(target_db, -80.0), clampf(delta * 8.0, 0.0, 1.0))
	_roll_player.pitch_scale = clampf(0.75 + speed * 0.4, 0.7, 1.4)
	_special_tick(delta)


# --- save ---------------------------------------------------------------------------
func save_state() -> Dictionary:
	return {"pal": palette_index, "hue": hue_value, "scale": shell_scale, "species": species_id, "trait": trait_id, "pos": global_position, "temp": temperature.temperature, "inc": incubation.to_dict(),
		"special": special, "genes": genes.duplicate(true)}


func load_state(d: Dictionary) -> void:
	species_id = str(d.get("species", species_id))
	trait_id = str(d.get("trait", trait_id))
	temperature.temperature = float(d.get("temp", temperature.temperature))
	incubation.from_dict(d.get("inc", {}))
