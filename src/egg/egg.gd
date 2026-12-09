class_name Egg
extends RigidBody3D
## The mysterious egg: a heavy, rollable rigid body with assisted pushing,
## a temperature model, shell reactions (frost, warmth, wetness), small
## signs of life and safety nets against falling off or getting stuck.

signal life_sign(kind: String)
signal recalled

const L := preload("res://src/world/layout.gd")
const LENGTH := 1.26
const RADIUS := 0.47
const PUSH_SPEED := 1.7
const PUSH_ACCEL := 5.0

var temperature := EggTemperature.new()
var zones: Array[TemperatureZone] = []
var resolver: AssetResolver
var ice_bath: IceBath

var _mat: ShaderMaterial
var _mesh: MeshInstance3D
var _wet := 0.0
var _pulse := 0.0
var _life_timer := 8.0
var _push_dir := Vector3.ZERO
var _push_time := 0.0
var _roll_player: AudioStreamPlayer3D
var _voice_player: AudioStreamPlayer3D
var _thud_player: AudioStreamPlayer3D
var _stuck_time := 0.0
var _last_good_pos := Vector3.ZERO
var _rng := RandomNumberGenerator.new()
var _poof: GPUParticles3D


func setup(res: AssetResolver) -> void:
	resolver = res
	name = "Egg"
	collision_layer = 4
	collision_mask = 1 | 2 | 16 | 32
	mass = 45.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.07, 0)
	linear_damp = 0.35
	angular_damp = 1.4
	continuous_cd = true
	can_sleep = true
	contact_monitor = true
	max_contacts_reported = 4
	var pm := PhysicsMaterial.new()
	pm.friction = 0.85
	pm.bounce = 0.08
	pm.rough = false
	physics_material_override = pm
	_rng.randomize()
	_build_mesh()
	_build_audio()
	_poof = _make_poof()
	add_child(_poof)
	body_entered.connect(_on_body_entered)


static func profile(rings: int) -> Array:
	var h := LENGTH * 0.5
	var pts := []
	for i in rings + 1:
		var th := PI * float(i) / rings
		var u := -cos(th)
		var r := RADIUS * sin(th) * (1.0 - 0.13 * u)
		pts.append(Vector2(maxf(r, 0.0), u * h))
	return pts


func _build_mesh() -> void:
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
	_mesh.mesh = k.commit(_mat)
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
	_last_good_pos = global_position
	if _roll_player.stream:
		_roll_player.play()


## Called by the gardener every physics frame while pushing.
func push(dir: Vector3, strength := 1.0) -> void:
	dir.y = 0.0
	if dir.length() < 0.01:
		return
	_push_dir = dir.normalized() * clampf(strength, 0.0, 1.0)
	_push_time = 0.12
	sleeping = false


func _physics_process(delta: float) -> void:
	_push_time -= delta
	var on_ground := get_contact_count() > 0
	if _push_time > 0.0 and _push_dir.length() > 0.01:
		var dir := _push_dir.normalized()
		var strength := _push_dir.length()
		var v := linear_velocity
		var vh := Vector3(v.x, 0, v.z)
		var desired := dir * PUSH_SPEED * strength
		var dv := desired - vh
		# never brake the egg sideways too hard; it should feel heavy
		var force := dv * mass * PUSH_ACCEL
		force = force.limit_length(mass * 9.0)
		apply_central_force(force)
		# encourage a true roll rather than a slide
		var axis := Vector3.UP.cross(dir)
		var target_w := axis * (desired.length() / RADIUS)
		var w_err := target_w - angular_velocity.project(axis)
		apply_torque(w_err * mass * 0.06)
		# turn the long axis across the push direction so it rolls nicely
		var a := global_basis.y
		var ah := Vector3(a.x, 0, a.z)
		if ah.length() > 0.5:
			ah = ah.normalized()
			var d := ah.dot(dir)
			var cross_y := ah.cross(dir).y
			apply_torque(Vector3(0, -d * cross_y * mass * 1.8, 0))
	# extra drag while in water
	if ice_bath and ice_bath.is_egg_in_water():
		linear_velocity *= exp(-delta * 1.6)
		angular_velocity *= exp(-delta * 1.2)
	_update_safety(delta, on_ground)


func _process(delta: float) -> void:
	var descs := []
	for z in zones:
		if is_instance_valid(z) and z.overlaps_body(self):
			descs.append(z.descriptor())
	temperature.step(delta, descs)
	var t := temperature.temperature
	var in_water := ice_bath != null and ice_bath.is_egg_in_water()
	if in_water:
		_wet = 1.0
	else:
		_wet = maxf(0.0, _wet - delta / 25.0)
	# chilly eggs gather a little condensation once out of the cold
	var condensation := clampf((10.0 - t) / 10.0, 0.0, 1.0) * 0.4
	_pulse = maxf(0.0, _pulse - delta * 0.6)
	_mat.set_shader_parameter("frost", smoothstep(9.0, 1.5, t) * (0.3 if in_water else 0.72))
	_mat.set_shader_parameter("warmth", smoothstep(25.0, 37.0, t))
	_mat.set_shader_parameter("wet", maxf(_wet, condensation))
	_mat.set_shader_parameter("pulse", _pulse)
	# rolling sound follows the rolling speed
	var spin := angular_velocity.length()
	var speed := linear_velocity.length()
	var rolling := get_contact_count() > 0 and speed > 0.08
	var target_db := linear_to_db(clampf(speed / 1.6, 0.0, 1.0) * 0.9) if rolling and not in_water else -80.0
	_roll_player.volume_db = lerpf(_roll_player.volume_db, maxf(target_db, -80.0), clampf(delta * 8.0, 0.0, 1.0))
	_roll_player.pitch_scale = clampf(0.75 + spin * 0.08, 0.7, 1.4)
	_update_life(delta)


func _update_life(delta: float) -> void:
	_life_timer -= delta
	if _life_timer > 0.0:
		return
	_life_timer = _rng.randf_range(9.0, 20.0)
	var roll := _rng.randf()
	if roll < 0.4:
		_wobble(1.0)
		_say("egg_wobble", "wobble")
	elif roll < 0.7:
		apply_central_impulse(Vector3(0, mass * 0.9, 0))
		_wobble(0.5)
		_say("egg_knock", "knock")
	else:
		_pulse = 1.0
		_say("egg_murmur", "murmur")


## Gentle rocking about the long axis, as if something shifted inside.
func _wobble(amount: float) -> void:
	sleeping = false
	var axis := global_basis.y
	var side := 1.0 if _rng.randf() < 0.5 else -1.0
	apply_torque_impulse(axis * side * mass * 0.35 * amount + Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)) * mass * 0.12 * amount)


func _say(sound: String, kind: String) -> void:
	if resolver:
		var s := resolver.get_audio(sound)
		if s:
			_voice_player.stream = s
			_voice_player.pitch_scale = _rng.randf_range(0.92, 1.08)
			_voice_player.play()
	life_sign.emit(kind)


## Gardener presses an ear to the shell: a heartbeat and a soft glow answer.
func listen() -> void:
	_pulse = 1.0
	_say("egg_heartbeat", "heartbeat")
	if _rng.randf() < 0.5:
		get_tree().create_timer(1.6).timeout.connect(func() -> void: _wobble(0.4))


func _on_body_entered(_body: Node) -> void:
	var impact := linear_velocity.length()
	if impact > 0.9 and _thud_player.stream and not _thud_player.playing:
		_thud_player.volume_db = linear_to_db(clampf(impact / 4.0, 0.15, 1.0))
		_thud_player.pitch_scale = _rng.randf_range(0.9, 1.1)
		_thud_player.play()


func _update_safety(delta: float, on_ground: bool) -> void:
	var p := global_position
	var outside := L.inside_margin(p.x, p.z) < 0.2
	if p.y < -2.5 or outside:
		_respawn_near(_last_good_pos)
		return
	if on_ground and linear_velocity.length() < 2.0 and L.inside_margin(p.x, p.z) > 1.0:
		_last_good_pos = p
	# if the egg ends up perched somewhere odd (e.g. on top of hay bales)
	if p.y > 1.6 and linear_velocity.length() < 0.05:
		_stuck_time += delta
		if _stuck_time > 3.0:
			_respawn_near(Vector3(p.x, 0, p.z))
	else:
		_stuck_time = 0.0


func _respawn_near(p: Vector3) -> void:
	var target := _nearest_path_point(p)
	teleport_to(target)


func _nearest_path_point(p: Vector3) -> Vector3:
	var best := Vector3(L.EGG_START.x, 0, L.EGG_START.z)
	var best_d := 1e9
	for ps in L.path_samples():
		for q: Vector2 in ps["pts"]:
			var d := Vector2(p.x, p.z).distance_to(q)
			if d < best_d:
				best_d = d
				best = Vector3(q.x, 0, q.y)
	return best


func teleport_to(p: Vector3) -> void:
	_poof.global_position = global_position
	_poof.restart()
	var xf := global_transform
	xf.origin = Vector3(p.x, L.height_at(p.x, p.z) + RADIUS + 0.35, p.z)
	xf.basis = Basis(Vector3.FORWARD, PI * 0.5).rotated(Vector3.UP, _rng.randf() * TAU)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, xf)
	global_transform = xf
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_last_good_pos = xf.origin
	recalled.emit()


## Bring the egg back in front of the gardener (keyboard "recall").
func recall_to(front_of: Vector3, facing: Vector3) -> void:
	var p := front_of + facing.normalized() * 1.4
	if L.inside_margin(p.x, p.z) < 1.2 or not _spot_clear(p):
		p = _nearest_path_point(front_of)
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
