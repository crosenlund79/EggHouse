class_name PlayerModel
extends Node3D
## The gardener's body: a chunky, toy-like figure in overalls and a straw
## hat, assembled from procedural parts and animated procedurally
## (idle breathing and blinking, walking, pushing the egg, listening).

const SKIN := Color(0.97, 0.80, 0.67)
const CHEEK := Color(0.96, 0.58, 0.55)
const HAIR := Color(0.55, 0.30, 0.18)
const SHIRT := Color(0.98, 0.92, 0.74)
const OVERALLS := Color(0.32, 0.50, 0.64)
const BOOTS := Color(0.43, 0.29, 0.20)
const HAT := Color(0.94, 0.80, 0.50)
const BAND := Color(0.86, 0.36, 0.30)

var hips: Node3D
var torso: Node3D
var head: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var _eyes: Array[Node3D] = []

var walk_amount := 0.0
var push_amount := 0.0
var listen_amount := 0.0
var carry_amount := 0.0
## Short full-body actions set by the gardener: "", "pet", "wave", "work",
## "tumble". action_amount blends them in and out.
var action := ""
var action_amount := 0.0
## Held items are parented here (in front of the chest).
var hand_anchor: Node3D
var _dizzy: Node3D
var phase := 0.0
var _t := 0.0
var _blink := 3.0
var _look_target := Vector3.ZERO
var _has_look := false


## Each gardener slot has its own overalls and neckerchief colour.
const SLOT_COLOURS := [
	[Color(0.32, 0.50, 0.64), Color(0.86, 0.36, 0.30)],
	[Color(0.70, 0.40, 0.34), Color(0.36, 0.60, 0.42)],
]

var overalls := OVERALLS
var band := BAND
## Look overrides (villagers reuse the gardener body with their own colours).
var skin := SKIN
var cheek := CHEEK
var hair := HAIR
var shirt := SHIRT
var boots := BOOTS
var hat_col := HAT
var hat_style := "straw"


func build(slot := 0, look := {}) -> void:
	name = "Model"
	var cols: Array = SLOT_COLOURS[clampi(slot, 0, SLOT_COLOURS.size() - 1)]
	overalls = cols[0]
	band = cols[1]
	for k: String in look:
		set(k, look[k])
	var mat := Materials.world()
	hips = _pivot(self, "Hips", Vector3(0, 0.42, 0))
	torso = _pivot(hips, "Torso", Vector3.ZERO)
	# torso: overalls bottom, shirt top, bib and straps
	var tk := MeshKit.new()
	tk.jitter = 0.02
	tk.add_lathe(Transform3D(), [Vector2(0.17, -0.06), Vector2(0.21, 0.04), Vector2(0.22, 0.16), Vector2(0.2, 0.3), Vector2(0.17, 0.38), Vector2(0.1, 0.44), Vector2(0.0, 0.45)], 16, shirt, func(t: float, y: float, a: float) -> Color:
		return overalls if y < 0.17 else shirt, true, false)
	tk.add_box(MeshKit.xf_at(Vector3(0, 0.24, 0.165), 0.0, Vector3.ONE, Vector3(-0.12, 0, 0)), Vector3(0.22, 0.18, 0.05), overalls, 0.03)
	for sx in [-1.0, 1.0]:
		tk.add_box(MeshKit.xf_at(Vector3(sx * 0.1, 0.3, 0.0), 0.0, Vector3.ONE, Vector3(0, 0, sx * 0.08)), Vector3(0.05, 0.2, 0.38), overalls, 0.02)
		tk.add_blob(MeshKit.xf_at(Vector3(sx * 0.085, 0.32, 0.19)), Vector3(0.022, 0.022, 0.015), Color(0.9, 0.75, 0.35), 1, 0.0)
	tk.add_box(MeshKit.xf_at(Vector3(0, 0.22, 0.2)), Vector3(0.08, 0.06, 0.02), overalls.darkened(0.15), 0.01)
	# neckerchief
	tk.add_torus(MeshKit.xf_at(Vector3(0, 0.42, 0.0)), 0.1, 0.035, band, 14, 5)
	tk.add_lathe(Transform3D(Basis(Vector3.RIGHT, 2.6), Vector3(0, 0.41, 0.1)), [Vector2(0.06, 0), Vector2(0.0, 0.1)], 4, band)
	_mesh(torso, tk, mat)
	# head
	head = _pivot(torso, "Head", Vector3(0, 0.47, 0.0))
	var hk := MeshKit.new()
	hk.jitter = 0.015
	hk.add_blob(MeshKit.xf_at(Vector3(0, 0.2, 0)), Vector3(0.235, 0.22, 0.225), skin, 2, 0.02, 1)
	hk.add_blob(MeshKit.xf_at(Vector3(0, 0.17, 0.215)), Vector3(0.035, 0.03, 0.03), skin.darkened(0.05), 1, 0.0)
	for sx in [-1.0, 1.0]:
		hk.add_blob(MeshKit.xf_at(Vector3(sx * 0.13, 0.13, 0.17)), Vector3(0.05, 0.03, 0.02), cheek, 1, 0.0)
		hk.add_blob(MeshKit.xf_at(Vector3(sx * 0.225, 0.19, 0.0)), Vector3(0.035, 0.05, 0.035), skin, 1, 0.0)
	# smile
	for i in 5:
		var a := lerpf(-0.6, 0.6, i / 4.0)
		hk.add_blob(MeshKit.xf_at(Vector3(sin(a) * 0.05, 0.11 - cos(a) * 0.02 + 0.02, 0.205)), Vector3(0.01, 0.007, 0.006), Color(0.55, 0.28, 0.25), 0, 0.0)
	# hair poking from under the hat
	for i in 9:
		var a := lerpf(-2.4, 2.4, i / 8.0) + PI * 0.5
		hk.add_blob(MeshKit.xf_at(Vector3(cos(a) * 0.2, 0.3, -sin(a) * 0.19), -a), Vector3(0.07, 0.06, 0.05), hair, 1, 0.2, i)
	hk.add_blob(MeshKit.xf_at(Vector3(0, 0.28, -0.12)), Vector3(0.2, 0.14, 0.13), hair, 1, 0.15, 3)
	# straw hat
	var hat_xf := Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, 0.33, -0.01))
	if hat_style == "straw":
		_straw_hat(hk, hat_xf)
	_mesh(head, hk, mat)
	_finish_build(mat)


func _straw_hat(hk: MeshKit, hat_xf: Transform3D) -> void:
	hk.add_lathe(hat_xf, [Vector2(0.4, -0.01), Vector2(0.4, 0.015), Vector2(0.3, 0.035), Vector2(0.2, 0.05), Vector2(0.19, 0.16), Vector2(0.16, 0.19), Vector2(0.0, 0.2)], 20, hat_col, func(t: float, y: float, a: float) -> Color:
		return hat_col.darkened(0.06 * (0.5 + 0.5 * sin(a * 18.0))), true, false)
	hk.add_lathe(hat_xf * Transform3D(Basis(), Vector3(0, 0.05, 0)), [Vector2(0.197, 0), Vector2(0.192, 0.05)], 20, band, Callable(), false, false)
	hk.add_blob(hat_xf * MeshKit.xf_at(Vector3(0.17, 0.09, 0.08)), Vector3(0.04, 0.04, 0.04), Color(0.98, 0.95, 0.9), 1, 0.2)
	hk.add_blob(hat_xf * MeshKit.xf_at(Vector3(0.18, 0.09, 0.1)), Vector3(0.015, 0.015, 0.015), Color(0.98, 0.8, 0.25), 0, 0.0)


func _finish_build(mat: Material) -> void:
	for sx in [-1.0, 1.0]:
		var eye := _pivot(head, "Eye", Vector3(sx * 0.08, 0.21, 0.2))
		var ek := MeshKit.new()
		ek.jitter = 0.0
		ek.add_blob(Transform3D(), Vector3(0.024, 0.034, 0.015), Color(0.16, 0.13, 0.14), 1, 0.0)
		ek.add_blob(MeshKit.xf_at(Vector3(0.008, 0.012, 0.012)), Vector3(0.007, 0.007, 0.004), Color(1, 1, 1), 0, 0.0)
		_mesh(eye, ek, mat)
		_eyes.append(eye)
	hand_anchor = _pivot(torso, "Hands", Vector3(0, 0.12, 0.42))
	_dizzy = _pivot(head, "Dizzy", Vector3(0, 0.62, 0))
	var dk := MeshKit.new()
	for i in 4:
		var a := TAU * i / 4.0
		dk.add_blob(MeshKit.xf_at(Vector3(cos(a) * 0.28, 0, sin(a) * 0.28)), Vector3(0.05, 0.05, 0.05), Color(1.0, 0.86, 0.3), 0, 0.0)
	_mesh(_dizzy, dk, Materials.emissive())
	_dizzy.visible = false
	# arms
	arm_l = _arm(torso, -1.0, mat)
	arm_r = _arm(torso, 1.0, mat)
	# legs
	leg_l = _leg(hips, -1.0, mat)
	leg_r = _leg(hips, 1.0, mat)


func _pivot(parent: Node3D, n: String, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.name = n
	p.position = pos
	parent.add_child(p)
	return p


func _mesh(parent: Node3D, k: MeshKit, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(mat)
	parent.add_child(mi)
	return mi


func _arm(parent: Node3D, side: float, mat: Material) -> Node3D:
	var shoulder := _pivot(parent, "ArmL" if side < 0 else "ArmR", Vector3(side * 0.21, 0.34, 0.0))
	var k := MeshKit.new()
	k.jitter = 0.015
	k.add_blob(MeshKit.xf_at(Vector3(side * 0.02, -0.02, 0)), Vector3(0.075, 0.075, 0.075), shirt, 1, 0.05)
	k.add_lathe(Transform3D(Basis(Vector3.FORWARD, PI - side * 0.12), Vector3(side * 0.02, 0.0, 0)), [Vector2(0.06, 0), Vector2(0.062, 0.1), Vector2(0.05, 0.13), Vector2(0.045, 0.25)], 10, shirt, func(t: float, y: float, a: float) -> Color:
		return shirt if y < 0.13 else skin, false, false)
	k.add_blob(MeshKit.xf_at(Vector3(side * 0.05, -0.29, 0.0)), Vector3(0.055, 0.06, 0.05), skin, 1, 0.05)
	_mesh(shoulder, k, mat)
	return shoulder


func _leg(parent: Node3D, side: float, mat: Material) -> Node3D:
	var hip := _pivot(parent, "LegL" if side < 0 else "LegR", Vector3(side * 0.1, 0.0, 0.0))
	var k := MeshKit.new()
	k.jitter = 0.015
	k.add_lathe(Transform3D(Basis(Vector3.FORWARD, PI), Vector3(0, 0.02, 0)), [Vector2(0.085, 0), Vector2(0.08, 0.2), Vector2(0.075, 0.3)], 10, overalls, Callable(), true, false)
	k.add_lathe(MeshKit.xf_at(Vector3(0, -0.42, 0.03)), [Vector2(0.075, 0), Vector2(0.085, 0.03), Vector2(0.085, 0.08), Vector2(0.07, 0.14)], 10, boots, Callable(), true, false)
	k.add_blob(MeshKit.xf_at(Vector3(0, -0.38, 0.08)), Vector3(0.075, 0.045, 0.08), boots, 1, 0.0, 0, 0.0, 0.5)
	k.add_torus(MeshKit.xf_at(Vector3(0, -0.27, 0.01)), 0.08, 0.018, overalls.lightened(0.15), 10, 4)
	_mesh(hip, k, mat)
	return hip


func look_at_point(p: Vector3, enabled: bool) -> void:
	_look_target = p
	_has_look = enabled


func set_dizzy(on: bool) -> void:
	_dizzy.visible = on


func animate(delta: float, speed: float, pushing: bool, listening: bool, carrying := false) -> bool:
	## Returns true when a foot touches the ground this frame (for footsteps).
	_t += delta
	carry_amount = move_toward(carry_amount, 1.0 if carrying and not pushing else 0.0, delta * 5.0)
	action_amount = move_toward(action_amount, 1.0 if action != "" else 0.0, delta * 5.0)
	if _dizzy.visible:
		_dizzy.rotation.y += delta * 5.0
	walk_amount = move_toward(walk_amount, clampf(speed / 2.4, 0.0, 1.0), delta * 4.0)
	push_amount = move_toward(push_amount, 1.0 if pushing else 0.0, delta * 4.0)
	listen_amount = move_toward(listen_amount, 1.0 if listening else 0.0, delta * 3.0)
	var prev_phase := phase
	var cadence := lerpf(7.5, 9.5, push_amount)
	phase += delta * cadence * (0.25 + walk_amount * 0.75) if walk_amount > 0.02 else 0.0
	var step := sin(phase)
	var w := walk_amount
	var breath := sin(_t * 2.2)
	# hips bob and lean
	hips.position.y = 0.42 + absf(cos(phase)) * 0.035 * w - 0.02 * push_amount - 0.06 * listen_amount
	hips.rotation.y = step * 0.08 * w
	torso.rotation.x = lerpf(0.04 * w, 0.42, push_amount) + 0.35 * listen_amount
	torso.rotation.z = -step * 0.04 * w
	torso.scale = Vector3(1.0 - breath * 0.008, 1.0 + breath * 0.012, 1.0)
	# legs
	var stride := lerpf(0.55, 0.42, push_amount)
	leg_l.rotation.x = step * stride * w - 0.25 * push_amount
	leg_r.rotation.x = -step * stride * w + 0.15 * push_amount
	leg_l.rotation.z = 0.0
	leg_r.rotation.z = 0.0
	# arms: swing when walking, reach forward when pushing / listening
	var swing := step * 0.5 * w * (1.0 - push_amount)
	var reach := -1.35 * push_amount
	arm_l.rotation.x = -swing + reach - 0.9 * listen_amount
	arm_r.rotation.x = swing + reach - 0.2 * listen_amount
	arm_l.rotation.z = -0.08 - breath * 0.02 + 0.25 * push_amount
	arm_r.rotation.z = 0.08 + breath * 0.02 - 0.25 * push_amount
	# carrying something: both arms forward, cradling it
	var c := carry_amount * (1.0 - action_amount)
	arm_l.rotation.x = lerpf(arm_l.rotation.x, -1.05 + swing * 0.2, c)
	arm_r.rotation.x = lerpf(arm_r.rotation.x, -1.05 - swing * 0.2, c)
	arm_l.rotation.z = lerpf(arm_l.rotation.z, 0.35, c)
	arm_r.rotation.z = lerpf(arm_r.rotation.z, -0.35, c)
	var a := action_amount
	match action:
		"pet":
			torso.rotation.x = lerpf(torso.rotation.x, 0.45, a)
			arm_r.rotation.x = lerpf(arm_r.rotation.x, -1.25 + sin(_t * 7.0) * 0.25, a)
			arm_r.rotation.z = lerpf(arm_r.rotation.z, -0.15, a)
		"wave":
			arm_r.rotation.x = lerpf(arm_r.rotation.x, -0.2, a)
			arm_r.rotation.z = lerpf(arm_r.rotation.z, 2.5 + sin(_t * 9.0) * 0.35, a)
			head.rotation.x = lerpf(head.rotation.x, -0.25, a)
		"work":
			torso.rotation.x = lerpf(torso.rotation.x, 0.3, a)
			arm_l.rotation.x = lerpf(arm_l.rotation.x, -1.1 + sin(_t * 9.0) * 0.45, a)
			arm_r.rotation.x = lerpf(arm_r.rotation.x, -1.1 - sin(_t * 9.0) * 0.45, a)
		"tumble":
			arm_l.rotation.z = lerpf(arm_l.rotation.z, -2.4 + sin(_t * 14.0) * 0.4, a)
			arm_r.rotation.z = lerpf(arm_r.rotation.z, 2.4 - sin(_t * 14.0) * 0.4, a)
			leg_l.rotation.x = lerpf(leg_l.rotation.x, sin(_t * 16.0) * 0.8, a)
			leg_r.rotation.x = lerpf(leg_r.rotation.x, -sin(_t * 16.0) * 0.8, a)
	# head: gentle look-around, follow the egg when close
	var look_yaw := sin(_t * 0.4) * 0.15 * (1.0 - w)
	var look_pitch := 0.0
	if _has_look:
		var local := to_local(_look_target)
		look_yaw = clampf(atan2(local.x, local.z), -0.8, 0.8)
		look_pitch = clampf(-atan2(local.y - 0.9, Vector2(local.x, local.z).length()), -0.3, 0.4)
	head.rotation.y = lerp_angle(head.rotation.y, look_yaw * (1.0 - listen_amount), clampf(delta * 4.0, 0.0, 1.0))
	head.rotation.x = lerpf(head.rotation.x, look_pitch * 0.5 - torso.rotation.x * 0.5 + 0.1 * push_amount, clampf(delta * 4.0, 0.0, 1.0))
	head.rotation.z = lerpf(head.rotation.z, 0.45 * listen_amount, clampf(delta * 4.0, 0.0, 1.0))
	# blink
	_blink -= delta
	var eye_scale := 1.0
	if _blink < 0.12:
		eye_scale = 0.15
	if _blink < 0.0:
		_blink = randf_range(2.0, 5.0)
	for e in _eyes:
		e.scale.y = eye_scale
	# footfall: when the step sine changes sign
	return w > 0.15 and signf(sin(prev_phase)) != signf(step)
