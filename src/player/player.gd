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
## Mirrors a gardener driven by the other computer (LAN): no local physics.
var puppet := false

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
	add_to_group("gardeners")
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
	model.build(id)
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
		begin_listen()
		egg.listen()
		return true
	return false


## Kneel with an ear to the shell (the pose; the egg reacts separately).
func begin_listen() -> void:
	is_listening = true
	_listen_time = 2.6
	if egg and is_instance_valid(egg):
		face_towards(egg.global_position)
	NetSync.fx(self, "begin_listen")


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
	NetSync.fx(self, "play_action", [action_name, duration])


func play_sound(sound: String, volume_db := 0.0, pitch := 1.0) -> void:
	if resolver:
		var s := resolver.get_audio(sound)
		if s:
			_fx_player.stream = s
			_fx_player.volume_db = volume_db
			_fx_player.pitch_scale = pitch
			_fx_player.play()
	NetSync.fx(self, "play_sound", [sound, volume_db, pitch])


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
	if puppet:
		_puppet_physics(delta)
		return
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
	if footfall and (is_on_floor() or (puppet and _net_floor)):
		var on_path := (DestTerrain.current.path_distance(global_position.x, global_position.z) if DestTerrain.current else L.path_distance(global_position.x, global_position.z)) < 0.0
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


# --- network mirror -------------------------------------------------------------
var _net_pos := Vector3.ZERO
var _net_yaw := 0.0
var _net_vel := Vector3.ZERO
var _net_intent := Vector3.ZERO
var _net_floor := true
var _net_seen := false


func make_puppet() -> void:
	puppet = true
	recovery.set_physics_process(false)
	_net_pos = global_position


## Fast state this machine sends for its own gardener.
func net_fast() -> Array:
	var flags := (1 if is_pushing else 0) | (2 if is_listening else 0) | (4 if is_on_floor() else 0) | (8 if _tumble > 0.0 else 0)
	return [player_id, global_position, model.rotation.y, velocity, intent_move if not busy() else Vector3.ZERO, flags, model.action]


func net_fast_apply(s: Array) -> void:
	_net_pos = s[1]
	_net_yaw = float(s[2])
	_net_vel = s[3]
	_net_intent = s[4]
	var flags := int(s[5])
	is_pushing = flags & 1 != 0
	is_listening = flags & 2 != 0
	_net_floor = flags & 4 != 0
	var tumbling := flags & 8 != 0
	if tumbling and _tumble <= 0.0:
		_tumble = 0.01
	elif not tumbling and _tumble > 0.0:
		_tumble = 0.0
		model.rotation = Vector3(0, model.rotation.y, 0)
	var act := str(s[6])
	if act != model.action and act in ["", "tumble"]:
		model.action = act
	if not _net_seen:
		_net_seen = true
		global_position = _net_pos


## Held item and freeze come from the host (it owns the shared items).
func net_state() -> Dictionary:
	return {"h": held, "fz": frozen}


func net_apply(d: Dictionary) -> void:
	var h: Dictionary = d.get("h", {})
	if h != held:
		set_held(h)
	frozen = bool(d.get("fz", false))


func _puppet_physics(delta: float) -> void:
	var k := clampf(delta * 15.0, 0.0, 1.0)
	if global_position.distance_to(_net_pos) > 3.0:
		global_position = _net_pos
	else:
		global_position = global_position.lerp(_net_pos, k)
	velocity = _net_vel
	_action_time = maxf(0.0, _action_time - delta)
	if _action_time <= 0.0 and model.action in ["pet", "work", "wave"]:
		model.action = ""
	if _tumble > 0.0:
		_tumble += delta
		model.rotation.x += delta * 9.0
		model.rotation.z = sin(_tumble * 6.0) * 0.5
	else:
		model.rotation.y = lerp_angle(model.rotation.y, _net_yaw, k)
	# the host lets a remote gardener push the shared egg
	if Net.simulates() and is_pushing and egg and is_instance_valid(egg) and _net_intent.length() > 0.2:
		egg.push(_net_intent, minf(_net_intent.length(), 1.0))
