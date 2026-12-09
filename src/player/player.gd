class_name Player
extends CharacterBody3D
## The gardener. Movement is driven by an intent vector (set each frame by
## the local input handler; later a network peer could set it instead), so
## the character itself never reads devices directly.

signal footstep(on_path: bool)

const L := preload("res://src/world/layout.gd")
const WALK_SPEED := 2.7
const PUSH_WALK_SPEED := 1.7
const ACCEL := 14.0
const GRAVITY := 18.0
const PUSH_REACH := 0.32

## World-space desired movement (length 0..1). Set by the input handler.
var intent_move := Vector3.ZERO
var egg: Egg
var model: PlayerModel
var is_pushing := false
var is_listening := false
var resolver: AssetResolver

var _listen_time := 0.0
var _push_hold := 0.0
var _step_player: AudioStreamPlayer3D
var _rng := RandomNumberGenerator.new()


func setup(res: AssetResolver) -> void:
	resolver = res
	name = "Gardener"
	collision_layer = 2
	collision_mask = 1 | 4 | 16
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.3
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.26
	cap.height = 1.1
	cs.shape = cap
	cs.position = Vector3(0, 0.55, 0)
	add_child(cs)
	model = PlayerModel.new()
	add_child(model)
	model.build()
	_step_player = AudioStreamPlayer3D.new()
	_step_player.unit_size = 4.0
	add_child(_step_player)
	_rng.randomize()


## Kneel and press an ear to the shell, if the egg is close enough.
func request_listen() -> void:
	if egg and _distance_to_egg_surface() < 0.6 and not is_pushing:
		is_listening = true
		_listen_time = 2.6
		var to_egg := egg.global_position - global_position
		to_egg.y = 0
		if to_egg.length() > 0.01:
			model.rotation.y = atan2(to_egg.x, to_egg.z)
		egg.listen()


func _distance_to_egg_surface() -> float:
	if not egg:
		return 1e9
	var d := egg.global_position - global_position
	d.y = 0
	return d.length() - Egg.RADIUS - 0.26


func _physics_process(delta: float) -> void:
	var move := intent_move
	move.y = 0
	if move.length() > 1.0:
		move = move.normalized()
	if is_listening:
		_listen_time -= delta
		if _listen_time <= 0.0 or move.length() > 0.3:
			is_listening = false
		else:
			move = Vector3.ZERO
	# pushing: moving into the egg while touching it
	var pushing_now := false
	if egg and move.length() > 0.2:
		var to_egg := egg.global_position - global_position
		to_egg.y = 0
		var dist := to_egg.length() - Egg.RADIUS - 0.26
		if dist < PUSH_REACH and to_egg.normalized().dot(move.normalized()) > 0.45:
			pushing_now = true
	_push_hold = 0.15 if pushing_now else maxf(0.0, _push_hold - delta)
	is_pushing = _push_hold > 0.0
	var max_speed := PUSH_WALK_SPEED if is_pushing else WALK_SPEED
	var target := move * max_speed
	var hv := Vector3(velocity.x, 0, velocity.z)
	hv = hv.move_toward(target, ACCEL * delta)
	velocity.x = hv.x
	velocity.z = hv.z
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()
	if pushing_now:
		egg.push(move, move.length())
	# face the movement direction (or the egg while pushing)
	var face := hv
	if is_pushing and egg:
		face = (egg.global_position - global_position).lerp(move, 0.5)
		face.y = 0
	if face.length() > 0.15:
		var yaw := atan2(face.x, face.z)
		model.rotation.y = lerp_angle(model.rotation.y, yaw, clampf(delta * 10.0, 0.0, 1.0))
	# keep inside the island even if something odd happens
	if global_position.y < -3.0:
		global_position = Vector3(L.PLAYER_START.x, 0.5, L.PLAYER_START.z)
		velocity = Vector3.ZERO


func _process(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	if egg:
		var near := global_position.distance_to(egg.global_position) < 3.5
		model.look_at_point(egg.global_position, near)
	var footfall := model.animate(delta, speed, is_pushing, is_listening)
	if footfall and is_on_floor():
		var on_path := L.path_distance(global_position.x, global_position.z) < 0.0
		footstep.emit(on_path)
		if resolver:
			var s := resolver.get_audio("footstep_path" if on_path else "footstep_grass")
			if s:
				_step_player.stream = s
				_step_player.pitch_scale = _rng.randf_range(0.85, 1.15)
				_step_player.volume_db = _rng.randf_range(-9.0, -6.0)
				_step_player.play()
