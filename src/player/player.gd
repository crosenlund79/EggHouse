class_name Player
extends CharacterBody3D
## A gardener. Movement is driven by an intent vector (set each frame by
## the local input handler; later a network peer could set it instead), so
## the character itself never reads devices directly. Each gardener has
## its own id, carried item and fall recovery, so two can share the island.

signal footstep(on_path: bool)
signal fell_off(who: String)
signal item_changed(item: Dictionary)

const L := preload("res://src/world/layout.gd")
const WALK_SPEED := 2.7
const PUSH_WALK_SPEED := 1.6
const ACCEL := 14.0
const GRAVITY := 18.0
const PUSH_REACH := 0.32

## World-space desired movement (length 0..1). Set by the input handler.
var intent_move := Vector3.ZERO
var player_id := 1
var egg: Egg
var model: PlayerModel
var is_pushing := false
var is_listening := false
var resolver: AssetResolver
var recovery: FallRecovery
## The one thing in this gardener's hands ({} = empty).
var held := {}
## Cut-scenes and short actions stop movement input.
var frozen := false
## The interactable this gardener would use (chosen by InteractionSystem).
var focus: Interactable

var _listen_time := 0.0
var _push_hold := 0.0
var _action_time := 0.0
var _held_visual: Node3D
var _step_player: AudioStreamPlayer3D
var _fx_player: AudioStreamPlayer3D
var _rng := RandomNumberGenerator.new()
var _gravity_scale := 1.0
var _tumble := 0.0


func setup(res: AssetResolver, id := 1) -> void:
	resolver = res
	player_id = id
	name = "Gardener%d" % id
	collision_layer = 2
	collision_mask = 1 | 4 | 64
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
	_fx_player = AudioStreamPlayer3D.new()
	_fx_player.unit_size = 6.0
	add_child(_fx_player)
	_rng.randomize()
	recovery = FallRecovery.new()
	recovery.name = "FallRecovery"
	recovery.who = "player"
	add_child(recovery)
	recovery.fell.connect(func(w: String) -> void: fell_off.emit(w))


## Kneel and press an ear to the shell, if the egg is close enough.
func request_listen() -> bool:
	if egg and is_instance_valid(egg) and _distance_to_egg_surface() < 0.7 and not is_pushing and not busy():
		is_listening = true
		_listen_time = 2.6
		face_towards(egg.global_position)
		egg.listen()
		return true
	return false


func busy() -> bool:
	return frozen or recovery.is_busy() or _action_time > 0.0


func face_towards(p: Vector3) -> void:
	var d := p - global_position
	d.y = 0
	if d.length() > 0.01:
		model.rotation.y = atan2(d.x, d.z)


func facing() -> Vector3:
	return Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))


## Plays a short body action ("pet", "work", "wave") and pauses walking.
func play_action(action_name: String, duration: float) -> void:
	model.action = action_name
	_action_time = duration


func play_sound(sound: String, volume_db := 0.0, pitch := 1.0) -> void:
	if resolver:
		var s := resolver.get_audio(sound)
		if s:
			_fx_player.stream = s
			_fx_player.volume_db = volume_db
			_fx_player.pitch_scale = pitch
			_fx_player.play()


# --- carrying -----------------------------------------------------------
func take(item: Dictionary) -> bool:
	if not held.is_empty():
		return false
	set_held(item)
	play_sound("pickup", -4.0, _rng.randf_range(0.95, 1.1))
	return true


func set_held(item: Dictionary) -> void:
	held = item.duplicate(true)
	if _held_visual:
		_held_visual.queue_free()
		_held_visual = null
	if not held.is_empty():
		_held_visual = Items.make_visual(held)
		model.hand_anchor.add_child(_held_visual)
		if held.get("kind", "") in ["brush", "scoop"]:
			_held_visual.rotation.y = PI * 0.5
	item_changed.emit(held)


func clear_held() -> void:
	set_held({})


## Puts the carried item down in front (or throws the ball).
func drop_item(parent: Node) -> Pickup:
	if held.is_empty() or busy():
		return null
	var it := held.duplicate(true)
	var throw: bool = it.get("kind", "") == "ball"
	clear_held()
	var f := facing()
	var start := global_position + f * (0.55 if not throw else 0.4) + Vector3(0, 0.9 if throw else 0.35, 0)
	var p := Pickup.spawn(parent, it, start, resolver, _home_for(it))
	if throw:
		p.linear_velocity = f * 6.5 + Vector3(0, 3.2, 0) + velocity * 0.5
		play_action("wave", 0.25)
	else:
		play_sound("drop", -6.0)
	return p


## Tools and toys remember where they live, so they come back if lost.
func _home_for(it: Dictionary) -> Vector3:
	return it.get("home", global_position) if it.has("home") else global_position


func _distance_to_egg_surface() -> float:
	if not egg or not is_instance_valid(egg):
		return 1e9
	var d := egg.global_position - global_position
	d.y = 0
	return d.length() - Egg.RADIUS - 0.26


func is_grounded() -> bool:
	return is_on_floor()


func _physics_process(delta: float) -> void:
	var move := intent_move
	move.y = 0
	if move.length() > 1.0:
		move = move.normalized()
	if busy():
		move = Vector3.ZERO
	_action_time = maxf(0.0, _action_time - delta)
	if _action_time <= 0.0 and model.action in ["pet", "work", "wave"]:
		model.action = ""
	if is_listening:
		_listen_time -= delta
		if _listen_time <= 0.0 or move.length() > 0.3:
			is_listening = false
		else:
			move = Vector3.ZERO
	# pushing: moving into the egg while touching it
	var pushing_now := false
	if egg and is_instance_valid(egg) and move.length() > 0.2:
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
	if is_on_floor() and _tumble <= 0.0:
		velocity.y = -0.5
	else:
		velocity.y -= GRAVITY * _gravity_scale * delta
		if _gravity_scale < 1.0:
			velocity.y = maxf(velocity.y, -2.2)  # floating down under the hat
	move_and_slide()
	if pushing_now:
		egg.push(move, move.length())
	var face := hv
	if is_pushing and egg:
		face = (egg.global_position - global_position).lerp(move, 0.5)
		face.y = 0
	if face.length() > 0.15 and not recovery.is_busy():
		var yaw := atan2(face.x, face.z)
		model.rotation.y = lerp_angle(model.rotation.y, yaw, clampf(delta * 10.0, 0.0, 1.0))
	if _tumble > 0.0:
		_tumble += delta
		model.rotation.x += delta * 9.0
		model.rotation.z = sin(_tumble * 6.0) * 0.5


func _process(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	if egg and is_instance_valid(egg):
		var near := global_position.distance_to(egg.global_position) < 3.5
		model.look_at_point(egg.global_position, near)
	var footfall := model.animate(delta, speed, is_pushing, is_listening, not held.is_empty())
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


# --- falling (FallRecovery parent contract) -------------------------------
func fall_started() -> void:
	_tumble = 0.01
	model.action = "tumble"
	is_listening = false
	play_sound("fall_whistle")


func fall_return(at: Vector3) -> void:
	_tumble = 0.0
	model.rotation = Vector3(0, model.rotation.y, 0)
	model.action = ""
	global_position = at
	velocity = Vector3.ZERO
	_gravity_scale = 0.35
	model.set_dizzy(true)


func fall_landed() -> void:
	_gravity_scale = 1.0
	play_sound("fall_land")
	get_tree().create_timer(1.6).timeout.connect(func() -> void: model.set_dizzy(false))
