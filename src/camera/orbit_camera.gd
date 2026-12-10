class_name OrbitCamera
extends Node3D
## Elevated, smoothly orbiting diorama camera. Follows the gardener, eases
## toward the centre of the island when zoomed far out, and drives the
## tilt-shift focus so the miniature look holds at every zoom level.

signal focus_changed(distance: float)

const L := preload("res://src/world/layout.gd")
const MIN_DIST := 4.5
const MAX_DIST := 40.0
const MIN_PITCH := deg_to_rad(18.0)
const MAX_PITCH := deg_to_rad(72.0)

var camera: Camera3D
var follow: Node3D
var secondary: Node3D  # the egg; kept in frame when close
## Where the camera may wander and what it looks at when zoomed far out
## (the homestead by default; an expedition island while travelling).
var bounds := Vector2(L.ISLAND_A - 3.0, L.ISLAND_B - 3.0)
var overview := Vector3(0, -0.5, 0.5)
var yaw := deg_to_rad(-20.0)
var pitch := deg_to_rad(42.0)
var distance := 14.0
var _yaw := yaw
var _pitch := pitch
var _dist := 38.0
var _target := Vector3.ZERO
var _dragging := false
## Keyboard axes, set by the input handler each frame (-1..1).
var key_rotate := 0.0
var key_zoom := 0.0
var key_tilt := 0.0
var _shake := 0.0
var _shake_t := 0.0


func _ready() -> void:
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = 32.0
	camera.near = 0.2
	camera.far = 250.0
	add_child(camera)
	camera.current = true
	_yaw = yaw - 0.9
	_pitch = deg_to_rad(52.0)


func snap() -> void:
	_yaw = yaw
	_pitch = pitch
	_dist = distance
	if follow:
		_target = _desired_target()
	_apply()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(0.88)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(1.0 / 0.88)
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		yaw -= mm.relative.x * 0.006
		pitch = clampf(pitch + mm.relative.y * 0.004, MIN_PITCH, MAX_PITCH)
	elif event is InputEventPanGesture:
		zoom_by(1.0 + (event as InputEventPanGesture).delta.y * 0.05)


func zoom_by(f: float) -> void:
	distance = clampf(distance * f, MIN_DIST, MAX_DIST)


func _desired_target() -> Vector3:
	var t := follow.global_position if follow else Vector3.ZERO
	if secondary and follow:
		var d := secondary.global_position.distance_to(follow.global_position)
		if d < 6.0:
			t = t.lerp(secondary.global_position, 0.35 * (1.0 - d / 6.0))
	t.y = maxf(t.y, 0.0) + 0.6
	# zoomed far out: drift toward the island centre to show it all
	var far := clampf((distance - 16.0) / (MAX_DIST - 20.0), 0.0, 1.0)
	t = t.lerp(overview, far)
	var flat := Vector2(t.x, t.z)
	flat = flat.clamp(-bounds, bounds)
	return Vector3(flat.x, t.y, flat.y)


func _process(delta: float) -> void:
	yaw += key_rotate * delta * 1.6
	pitch = clampf(pitch + key_tilt * delta * 0.9, MIN_PITCH, MAX_PITCH)
	if absf(key_zoom) > 0.01:
		zoom_by(exp(key_zoom * delta * 1.4))
	var k := 1.0 - exp(-delta * 5.0)
	var kd := 1.0 - exp(-delta * 3.5)
	_yaw = lerp_angle(_yaw, yaw, k)
	_pitch = lerpf(_pitch, pitch, k)
	_dist = lerpf(_dist, distance, kd)
	_target = _target.lerp(_desired_target(), 1.0 - exp(-delta * 4.0))
	_apply()


## A short rumble (a fully grown creature stomping about).
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func _apply() -> void:
	var dir := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	var off := Vector3.ZERO
	if _shake > 0.001:
		_shake_t += 0.016
		_shake = move_toward(_shake, 0.0, 0.016 * 1.5)
		off = Vector3(sin(_shake_t * 61.0), sin(_shake_t * 47.0 + 1.0), 0.0) * _shake * 0.15
	camera.global_position = _target + dir * _dist + off
	camera.look_at(_target + off * 0.5, Vector3.UP)
	focus_changed.emit(_dist)


## Horizontal basis for camera-relative movement.
func flat_forward() -> Vector3:
	return Vector3(-sin(_yaw), 0, -cos(_yaw))


func flat_right() -> Vector3:
	return Vector3(cos(_yaw), 0, -sin(_yaw))
