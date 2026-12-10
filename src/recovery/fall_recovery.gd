class_name FallRecovery
extends Node
## Per-entity fall handling, attached as a child of a gardener or the egg.
## There is no invisible wall: anything can tumble off the island edge.
##  1. While safe, remembers the last solid spot well inside the island.
##  2. Once the body has dropped below the rim outside the island, the
##     incident starts: `fell` is emitted exactly once (the score penalty
##     hangs off this), and the parent may play its comedy reaction.
##  3. After a short tumble the parent is put back above a safe path spot
##     and drops in (parachute / cartoon landing).
##  4. When it lands, `recovered` is emitted and a new incident may start.
## Each entity has its own component, so one gardener falling never
## interrupts another gardener or the egg (ready for two LAN players).
##
## Parent contract (all optional): fall_started(), fall_return(at: Vector3),
## fall_landed(), is_grounded() -> bool.

signal fell(who: String)
signal recovered(who: String)

enum State { SAFE, FALLING, RETURNING }

const L := preload("res://src/world/layout.gd")
const FALL_Y := -1.4
const TUMBLE_TIME := 1.8
const RETURN_TIMEOUT := 8.0
const DROP_HEIGHT := 7.0

var who := "player"
var state := State.SAFE
var last_safe := Vector3.ZERO
## Other bodies to keep clear of when choosing a landing spot.
var avoid: Array[Node3D] = []
var incidents := 0
var _t := 0.0
var _body: Node3D


func _ready() -> void:
	_body = get_parent() as Node3D
	last_safe = _body.global_position


func _physics_process(delta: float) -> void:
	if _body == null:
		return
	var p := _body.global_position
	match state:
		State.SAFE:
			if is_fall_position(p):
				_begin_fall()
			elif _grounded() and is_safe_ground(p):
				last_safe = p
		State.FALLING:
			_t += delta
			if _t >= TUMBLE_TIME:
				state = State.RETURNING
				_t = 0.0
				var spot := safe_spot(last_safe, avoid)
				if _body.has_method("fall_return"):
					_body.fall_return(spot + Vector3(0, DROP_HEIGHT, 0))
					NetSync.fx(_body, "fall_return", [spot + Vector3(0, DROP_HEIGHT, 0)])
				else:
					_body.global_position = spot + Vector3(0, DROP_HEIGHT, 0)
		State.RETURNING:
			_t += delta
			if (_t > 0.4 and _grounded() and _body.global_position.y > -0.8) or _t > RETURN_TIMEOUT:
				if _t > RETURN_TIMEOUT and not _grounded():
					# never strand anything mid-air: retry from the last safe spot
					_t = 0.0
					if _body.has_method("fall_return"):
						_body.fall_return(safe_spot(last_safe, avoid) + Vector3(0, 2.0, 0))
					return
				state = State.SAFE
				if _body.has_method("fall_landed"):
					_body.fall_landed()
					NetSync.fx(_body, "fall_landed")
				recovered.emit(who)


## Parachute delivery (a new egg): drop in from `at` like a fall return.
func deliver(at: Vector3) -> void:
	state = State.RETURNING
	_t = 0.0
	if _body.has_method("fall_return"):
		_body.fall_return(at)
		NetSync.fx(_body, "fall_return", [at])
	else:
		_body.global_position = at


func is_busy() -> bool:
	return state != State.SAFE


func _begin_fall() -> void:
	state = State.FALLING
	_t = 0.0
	incidents += 1
	if _body.has_method("fall_started"):
		_body.fall_started()
		NetSync.fx(_body, "fall_started")
	fell.emit(who)


func _grounded() -> bool:
	if _body.has_method("is_grounded"):
		return _body.is_grounded()
	return true


static func is_fall_position(p: Vector3) -> bool:
	if DestTerrain.current:
		return DestTerrain.current.is_fall_position(p)
	return p.y < FALL_Y and L.inside_margin(p.x, p.z) < 0.8


static func is_safe_ground(p: Vector3) -> bool:
	if DestTerrain.current:
		return DestTerrain.current.is_safe_ground(p)
	if L.inside_margin(p.x, p.z) < 1.6 or p.y < -0.3:
		return false
	return not L.ICE_POOL_RECT.grow(0.4).has_point(Vector2(p.x, p.z))


## Nearest point on a path to `near`, nudged clear of the bodies in `avoid`.
static func safe_spot(near: Vector3, avoid_bodies: Array = []) -> Vector3:
	if DestTerrain.current:
		return DestTerrain.current.safe_spot(near, avoid_bodies)
	var best := Vector3(L.PLAZA.x, 0, L.PLAZA.z)
	var best_d := INF
	for ps in L.path_samples():
		for q: Vector2 in ps["pts"]:
			if L.inside_margin(q.x, q.y) < 2.5:
				continue
			var d := Vector2(near.x, near.z).distance_to(q)
			var clash := false
			for b in avoid_bodies:
				if is_instance_valid(b) and Vector2(b.global_position.x, b.global_position.z).distance_to(q) < 1.6:
					clash = true
			if clash:
				d += 50.0
			if d < best_d:
				best_d = d
				best = Vector3(q.x, 0, q.y)
	best.y = L.height_at(best.x, best.z)
	return best
