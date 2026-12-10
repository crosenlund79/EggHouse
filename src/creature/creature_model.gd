class_name CreatureModel
extends Node3D
## Procedural, toy-like creature bodies for the three species, built in
## "unit" proportions (about 1 m tall) and scaled by the creature's growth.
## Animated procedurally: breathing, blinking, a species gait (hop,
## waddle, stomp) and poses for eating, sleeping, playing, sitting and
## happy/sad reactions. Ears, eyes and posture carry the mood.

var species := "fluffle"
var gait := "hop"
var body: Node3D
var head: Node3D
var mouth: Node3D
var tail: Node3D
var top: Node3D            # crest / flower that sways
var emote_anchor: Node3D
var eyes: Array[Node3D] = []
var brows: Array[Node3D] = []
## A short-lived facial expression on top of the pose: "mischief" (narrowed
## eyes, brows down, a wiggle), "disgust" (squeezed eyes, brows knotted),
## "surprise" (wide eyes, brows up). Set with express().
var expression := ""
var _expr_t := 0.0
var _expr_w := 0.0
var _brow_col := Color(0.3, 0.22, 0.2)
var ears: Array[Node3D] = []
var legs: Array[Node3D] = []
var wings: Array[Node3D] = []
var tears: GPUParticles3D

var body_base_y := 0.5
var walk := 0.0
var pose := "idle"
var mood := 0.0             # -1 miserable .. 1 delighted
var talk := 0.0             # mouth opening from vocalising
var size := 1.0
var look_yaw := 0.0
var _phase := 0.0
var _t := 0.0
var _blink := 2.0
var _pose_w := {}           # pose blend weights
var _ear_base := []
var _leg_base := []
var _rng := RandomNumberGenerator.new()


func build(species_id: String, seed_value: int, genes := {}) -> void:
	species = species_id
	_rng.seed = seed_value
	var info := Species.info(species)
	gait = info["gait"]
	var tint := _rng.randf_range(-0.04, 0.04) + float(genes.get("tint", 0.0))
	var col: Color = info["body"]
	col = Color.from_hsv(fposmod(col.h + tint, 1.0), col.s, col.v)
	var accent: Color = info["accent"]
	var detail: Color = info["detail"]
	body = _pivot(self, Vector3.ZERO)
	_brow_col = detail.darkened(0.35)
	match species:
		"snootle":
			_build_snootle(col, accent, detail)
		"moomph":
			_build_moomph(col, accent, detail)
		"mossfluff":
			_build_mossfluff(col, accent, detail)
		"bloomsnoot":
			_build_bloomsnoot(col, accent, detail)
		"flutternoot":
			_build_flutternoot(col, accent, detail)
		_:
			_build_fluffle(col, accent, detail)
	CreatureLook.apply(self, genes)
	emote_anchor = _pivot(self, Vector3(0, 1.25, 0))
	tears = _make_tears()
	head.add_child(tears)
	for e in ears:
		_ear_base.append(e.rotation)
	for l in legs:
		_leg_base.append(l.position)


# --- species builders -----------------------------------------------------
func _build_fluffle(col: Color, accent: Color, detail: Color) -> void:
	body_base_y = 0.5
	body.position.y = body_base_y
	var k := MeshKit.new()
	k.jitter = 0.03
	k.add_blob(Transform3D(), Vector3(0.42, 0.4, 0.4), col, 2, 0.07, 3, 0.0, 0.15, func(n: Vector3, _wp: Vector3) -> Color:
		if n.z > 0.35 and n.y < 0.15:
			return col.lerp(Color(1, 0.97, 0.92), 0.6)
		return col.lerp(accent, smoothstep(0.55, 0.95, n.y) * 0.7))
	for i in 9:
		var a := TAU * i / 9.0
		k.add_blob(MeshKit.xf_at(Vector3(cos(a) * 0.36, -0.12 + (i % 3) * 0.12, sin(a) * 0.36)), Vector3(0.12, 0.1, 0.12), col.lerp(accent, 0.15 * (i % 2)), 1, 0.2, i)
	_mesh(body, k)
	head = _pivot(body, Vector3(0, 0.04, 0))
	_add_eyes(head, Vector3(0.15, 0.08, 0.33), 0.1, Color(0.18, 0.13, 0.16))
	var c := MeshKit.new()
	for sx in [-1.0, 1.0]:
		c.add_blob(MeshKit.xf_at(Vector3(sx * 0.25, -0.06, 0.29)), Vector3(0.07, 0.04, 0.03), Color(0.98, 0.6, 0.62), 1, 0.0)
	_mesh(head, c)
	mouth = _pivot(head, Vector3(0, -0.02, 0.39))
	var bk := MeshKit.new()
	bk.add_lathe(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), [Vector2(0.06, 0.0), Vector2(0.0, 0.09)], 8, detail, Callable(), true, false)
	_mesh(mouth, bk)
	for sx in [-1.0, 1.0]:
		var crest := _pivot(head, Vector3(sx * 0.07, 0.35, 0.02))
		crest.rotation = Vector3(-0.2, 0, -sx * 0.35)
		var ck := MeshKit.new()
		ck.add_stick(Vector3.ZERO, Vector3(0, 0.16, -0.02), 0.025, 0.018, accent, 5)
		ck.add_blob(MeshKit.xf_at(Vector3(0, 0.18, -0.03)), Vector3(0.05, 0.06, 0.05), accent.lightened(0.15), 1, 0.1)
		_mesh(crest, ck)
		ears.append(crest)
		var wing := _pivot(body, Vector3(sx * 0.4, 0.0, -0.02))
		var wk := MeshKit.new()
		wk.add_blob(MeshKit.xf_at(Vector3(sx * 0.05, -0.04, 0), 0.0, Vector3.ONE, Vector3(0, 0, sx * 0.5)), Vector3(0.07, 0.17, 0.13), accent, 1, 0.1)
		_mesh(wing, wk)
		wings.append(wing)
		var leg := _pivot(self, Vector3(sx * 0.13, 0.17, 0.02))
		var lk := MeshKit.new()
		lk.add_stick(Vector3.ZERO, Vector3(0, -0.15, 0.0), 0.03, 0.025, detail, 5)
		for t in 3:
			lk.add_blob(MeshKit.xf_at(Vector3((t - 1) * 0.035, -0.155, 0.05)), Vector3(0.022, 0.018, 0.05), detail, 0, 0.0)
		_mesh(leg, lk)
		legs.append(leg)
	tail = _pivot(body, Vector3(0, 0.05, -0.38))
	var tk := MeshKit.new()
	for i in 3:
		tk.add_blob(MeshKit.xf_at(Vector3((i - 1) * 0.06, 0.08, -0.05), 0.0, Vector3.ONE, Vector3(-0.7, 0, (i - 1) * 0.4)), Vector3(0.04, 0.12, 0.03), accent, 1, 0.1)
	_mesh(tail, tk)
	top = ears[0]


func _build_snootle(col: Color, accent: Color, detail: Color) -> void:
	body_base_y = 0.36
	body.position.y = body_base_y
	var k := MeshKit.new()
	k.jitter = 0.025
	k.add_blob(Transform3D(), Vector3(0.28, 0.24, 0.5), col, 2, 0.04, 5, 0.0, 0.0, func(n: Vector3, _wp: Vector3) -> Color:
		return accent if n.y < -0.25 else col.lerp(col.darkened(0.25), smoothstep(0.3, 0.9, sin(n.z * 9.0) * n.y)))
	for i in 4:
		k.add_blob(MeshKit.xf_at(Vector3(0, 0.22, 0.25 - i * 0.18), 0.0, Vector3.ONE, Vector3(-0.3, 0, 0)), Vector3(0.03, 0.12 - i * 0.015, 0.09), detail, 1, 0.1)
	_mesh(body, k)
	head = _pivot(body, Vector3(0, 0.1, 0.46))
	var hk := MeshKit.new()
	hk.add_blob(Transform3D(), Vector3(0.23, 0.2, 0.23), col, 2, 0.03, 9)
	hk.add_blob(MeshKit.xf_at(Vector3(0, -0.08, 0.06)), Vector3(0.18, 0.1, 0.18), accent, 1, 0.02)
	_mesh(head, hk)
	_add_eyes(head, Vector3(0.11, 0.17, 0.08), 0.12, Color(0.12, 0.12, 0.18))
	mouth = _pivot(head, Vector3(0, -0.02, 0.18))
	var sk := MeshKit.new()
	sk.add_lathe(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), [Vector2(0.07, 0.0), Vector2(0.05, 0.16), Vector2(0.06, 0.25), Vector2(0.13, 0.33), Vector2(0.14, 0.36)], 14, col.lightened(0.1), Callable(), false, false)
	sk.add_cylinder(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, 0.35)), 0.12, 0.12, 0.01, 14, detail.darkened(0.3))
	_mesh(mouth, sk)
	for sx in [-1.0, 1.0]:
		var ear := _pivot(head, Vector3(sx * 0.2, 0.06, -0.06))
		ear.rotation = Vector3(0, sx * 0.6, sx * 0.4)
		var ek := MeshKit.new()
		ek.add_blob(MeshKit.xf_at(Vector3(sx * 0.08, 0, -0.04)), Vector3(0.1, 0.03, 0.08), detail, 1, 0.1)
		_mesh(ear, ek)
		ears.append(ear)
		for fz in [-1.0, 1.0]:
			var leg := _pivot(self, Vector3(sx * 0.2, 0.22, fz * 0.27))
			var lk := MeshKit.new()
			lk.add_stick(Vector3.ZERO, Vector3(sx * 0.04, -0.18, 0.02), 0.06, 0.05, col, 6)
			lk.add_blob(MeshKit.xf_at(Vector3(sx * 0.04, -0.2, 0.05)), Vector3(0.07, 0.035, 0.08), col.darkened(0.1), 1, 0.0)
			_mesh(leg, lk)
			legs.append(leg)
	tail = _pivot(body, Vector3(0, 0.0, -0.46))
	var tk := MeshKit.new()
	var pts := [Vector3.ZERO, Vector3(0, 0.02, -0.18), Vector3(0.04, 0.08, -0.34), Vector3(0.0, 0.18, -0.44)]
	for i in pts.size() - 1:
		tk.add_stick(pts[i], pts[i + 1], 0.09 - i * 0.025, 0.07 - i * 0.022, col, 6)
	tk.add_blob(MeshKit.xf_at(pts[-1] + Vector3(0, 0.04, 0)), Vector3(0.07, 0.07, 0.07), accent, 1, 0.2)
	_mesh(tail, tk)
	top = ears[0]


func _build_moomph(col: Color, accent: Color, detail: Color) -> void:
	body_base_y = 0.42
	body.position.y = body_base_y
	var k := MeshKit.new()
	k.jitter = 0.05
	var moss := FastNoiseLite.new()
	moss.seed = _rng.randi()
	moss.frequency = 3.0
	k.add_blob(Transform3D(), Vector3(0.56, 0.42, 0.5), col, 2, 0.1, 11, 0.0, 0.35, func(n: Vector3, _wp: Vector3) -> Color:
		if n.y < -0.35:
			return detail.lightened(0.15)
		var m := moss.get_noise_3dv(n) * 0.5 + 0.5
		return col.lerp(col.lightened(0.25), m).lerp(Color(0.72, 0.78, 0.4), smoothstep(0.7, 0.9, m) * 0.6))
	for i in 7:
		var a := _rng.randf() * TAU
		var p := Vector3(cos(a) * 0.4, 0.2 + _rng.randf() * 0.12, sin(a) * 0.36)
		k.add_blob(MeshKit.xf_at(p), Vector3(0.05, 0.05, 0.05), [Color(1, 0.95, 0.6), accent, Color(1, 1, 1)][i % 3], 0, 0.0)
	_mesh(body, k)
	head = _pivot(body, Vector3(0, -0.02, 0.0))
	_add_eyes(head, Vector3(0.17, 0.07, 0.46), 0.075, Color(0.12, 0.1, 0.1))
	mouth = _pivot(head, Vector3(0, -0.1, 0.48))
	var mk := MeshKit.new()
	mk.add_blob(Transform3D(), Vector3(0.12, 0.04, 0.03), Color(0.35, 0.18, 0.18), 1, 0.0)
	mk.add_box(MeshKit.xf_at(Vector3(0.04, 0.025, 0.015)), Vector3(0.035, 0.03, 0.02), Color(1, 0.98, 0.92), 0.005)
	_mesh(mouth, mk)
	var c := MeshKit.new()
	for sx in [-1.0, 1.0]:
		c.add_blob(MeshKit.xf_at(Vector3(sx * 0.3, -0.04, 0.4)), Vector3(0.07, 0.04, 0.03), Color(0.95, 0.6, 0.58), 1, 0.0)
	_mesh(head, c)
	top = _pivot(body, Vector3(0, 0.38, 0.02))
	var fk := MeshKit.new()
	fk.add_stick(Vector3.ZERO, Vector3(0.02, 0.22, 0), 0.025, 0.02, Color(0.4, 0.62, 0.3), 5)
	for i in 6:
		var a := TAU * i / 6.0
		fk.add_blob(MeshKit.xf_at(Vector3(cos(a) * 0.09 + 0.02, 0.24, sin(a) * 0.09), -a, Vector3.ONE, Vector3(0.35, 0, 0)), Vector3(0.08, 0.025, 0.05), accent, 1, 0.1)
	fk.add_blob(MeshKit.xf_at(Vector3(0.02, 0.25, 0)), Vector3(0.05, 0.035, 0.05), Color(1.0, 0.85, 0.35), 1, 0.1)
	fk.add_blob(MeshKit.xf_at(Vector3(0.06, 0.08, 0), 0.0, Vector3.ONE, Vector3(0, 0, -0.8)), Vector3(0.07, 0.02, 0.04), Color(0.45, 0.7, 0.32), 1, 0.1)
	_mesh(top, fk)
	for sx in [-1.0, 1.0]:
		var ear := _pivot(head, Vector3(sx * 0.48, 0.16, 0.1))
		ear.rotation = Vector3(0, 0, sx * 0.3)
		var ek := MeshKit.new()
		ek.add_blob(MeshKit.xf_at(Vector3(sx * 0.1, 0, 0)), Vector3(0.13, 0.035, 0.08), col.lightened(0.2), 1, 0.1)
		_mesh(ear, ek)
		ears.append(ear)
		for fz in [-1.0, 1.0]:
			var leg := _pivot(self, Vector3(sx * 0.32, 0.2, fz * 0.26))
			var lk := MeshKit.new()
			lk.add_cylinder(MeshKit.xf_at(Vector3(0, -0.2, 0)), 0.12, 0.11, 0.2, 10, detail)
			for t in 3:
				lk.add_blob(MeshKit.xf_at(Vector3((t - 1) * 0.06, -0.19, 0.11)), Vector3(0.03, 0.025, 0.02), Color(0.92, 0.88, 0.78), 0, 0.0)
			_mesh(leg, lk)
			legs.append(leg)
	tail = _pivot(body, Vector3(0, -0.1, -0.48))
	var tk := MeshKit.new()
	tk.add_blob(Transform3D(), Vector3(0.08, 0.07, 0.06), col.darkened(0.1), 1, 0.2)
	_mesh(tail, tk)


# --- hybrids (Milestone 004): a parent's body plan, the other parent's features ---
## Fluffle + Moomph: a round, feathery puff grown over with moss, a flower
## where the crest feathers were, and stout little moomph feet.
func _build_mossfluff(col: Color, accent: Color, detail: Color) -> void:
	_build_fluffle(col, accent, detail)
	gait = "hop"
	var moss := FastNoiseLite.new()
	moss.seed = _rng.randi()
	moss.frequency = 3.2
	var k := MeshKit.new()
	for i in 14:
		var n := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.15, 1.0), _rng.randf_range(-1, 0.4)).normalized()
		var g := Color(0.48, 0.64, 0.32).lerp(Color(0.7, 0.78, 0.42), moss.get_noise_3dv(n * 3.0) * 0.5 + 0.5)
		k.add_blob(MeshKit.xf_at(Vector3(n.x * 0.4, n.y * 0.38, n.z * 0.38)), Vector3(0.11, 0.05, 0.11), g, 1, 0.25, i)
	for i in 4:
		var a := _rng.randf() * TAU
		k.add_blob(MeshKit.xf_at(Vector3(cos(a) * 0.3, 0.28, sin(a) * 0.28)), Vector3.ONE * 0.035, [Color(1, 0.95, 0.6), Color(1, 1, 1)][i % 2], 0, 0.0)
	_mesh(body, k)
	# a moomph flower replaces the feather crest
	for e in ears:
		for c in e.get_children():
			c.queue_free()
	var fk := MeshKit.new()
	fk.add_stick(Vector3.ZERO, Vector3(0.0, 0.12, 0), 0.02, 0.016, Color(0.4, 0.62, 0.3), 5)
	for i in 5:
		var a := TAU * i / 5.0
		fk.add_blob(MeshKit.xf_at(Vector3(cos(a) * 0.06, 0.14, sin(a) * 0.06), -a, Vector3.ONE, Vector3(0.35, 0, 0)), Vector3(0.06, 0.02, 0.035), Color(0.96, 0.6, 0.8), 1, 0.1)
	fk.add_blob(MeshKit.xf_at(Vector3(0, 0.15, 0)), Vector3(0.035, 0.025, 0.035), Color(1.0, 0.85, 0.35), 1, 0.1)
	_mesh(ears[0], fk)
	var lk := MeshKit.new()
	lk.add_blob(MeshKit.xf_at(Vector3(0, 0.0, 0.0)), Vector3(0.05, 0.03, 0.05), Color(0.62, 0.8, 0.4), 1, 0.2)
	_mesh(ears[1], lk)
	for l in legs:
		for c in l.get_children():
			c.queue_free()
		var sk := MeshKit.new()
		sk.add_cylinder(MeshKit.xf_at(Vector3(0, -0.16, 0)), 0.07, 0.065, 0.16, 8, detail.darkened(0.15))
		for t in 3:
			sk.add_blob(MeshKit.xf_at(Vector3((t - 1) * 0.035, -0.155, 0.065)), Vector3(0.02, 0.016, 0.014), Color(0.92, 0.88, 0.78), 0, 0.0)
		_mesh(l, sk)


## Moomph + Snootle: a long, wiggly snootle body with a mossy back that
## blooms along the spine, and a flower growing out of its trumpet nose.
func _build_bloomsnoot(col: Color, accent: Color, detail: Color) -> void:
	_build_snootle(col, accent, detail)
	gait = "waddle"
	var k := MeshKit.new()
	for i in 6:
		var z := 0.32 - i * 0.13
		k.add_blob(MeshKit.xf_at(Vector3(0, 0.2, z)), Vector3(0.16, 0.06, 0.1), Color(0.5, 0.66, 0.34).lerp(Color(0.66, 0.76, 0.4), float(i % 2)), 1, 0.25, i)
		if i % 2 == 0:
			for p in 5:
				var a := TAU * p / 5.0
				k.add_blob(MeshKit.xf_at(Vector3(cos(a) * 0.045, 0.27, z + sin(a) * 0.045), -a), Vector3(0.04, 0.015, 0.025), [Color(0.98, 0.7, 0.82), Color(1, 0.95, 0.7), Color(0.85, 0.75, 1.0)][int(i / 2.0)], 1, 0.0)
			k.add_blob(MeshKit.xf_at(Vector3(0, 0.28, z)), Vector3.ONE * 0.022, Color(1, 0.85, 0.3), 0, 0.0)
	_mesh(body, k)
	var nk := MeshKit.new()
	for p in 6:
		var a := TAU * p / 6.0
		nk.add_blob(MeshKit.xf_at(Vector3(cos(a) * 0.13, sin(a) * 0.13, 0.37)), Vector3(0.06, 0.06, 0.02), Color(0.98, 0.62, 0.78), 1, 0.05)
	_mesh(mouth, nk)
	for l in legs:
		var fk := MeshKit.new()
		fk.add_blob(MeshKit.xf_at(Vector3(0, -0.2, 0.05)), Vector3(0.085, 0.04, 0.09), detail.darkened(0.2), 1, 0.0)
		_mesh(l, fk)


## Fluffle + Snootle: a fluffy round body with big fluttering wings, the
## snootle's trumpet nose and its curly tail.
func _build_flutternoot(col: Color, accent: Color, detail: Color) -> void:
	_build_fluffle(col, accent, detail)
	gait = "hop"
	for c in mouth.get_children():
		c.queue_free()
	var sk := MeshKit.new()
	sk.add_lathe(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), [Vector2(0.06, 0.0), Vector2(0.04, 0.1), Vector2(0.05, 0.17), Vector2(0.1, 0.23), Vector2(0.11, 0.25)], 14, Color(0.45, 0.76, 0.72), Callable(), false, false)
	sk.add_cylinder(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, 0.245)), 0.095, 0.095, 0.01, 14, detail.darkened(0.3))
	_mesh(mouth, sk)
	for w in wings:
		w.scale = Vector3(1.5, 1.6, 1.5)
		var wk := MeshKit.new()
		for f in 3:
			wk.add_blob(MeshKit.xf_at(Vector3(signf(w.position.x) * (0.08 + f * 0.02), -0.1 - f * 0.05, -0.04 - f * 0.03)), Vector3(0.04, 0.08, 0.03), Color(0.45, 0.76, 0.72).lerp(accent, f * 0.3), 1, 0.05)
		_mesh(w, wk)
	for c in tail.get_children():
		c.queue_free()
	var tk := MeshKit.new()
	var pts := [Vector3.ZERO, Vector3(0, 0.0, -0.14), Vector3(0.04, 0.08, -0.25), Vector3(0.0, 0.18, -0.3)]
	for i in pts.size() - 1:
		tk.add_stick(pts[i], pts[i + 1], 0.06 - i * 0.015, 0.045 - i * 0.014, Color(0.45, 0.76, 0.72), 6)
	tk.add_blob(MeshKit.xf_at(pts[-1] + Vector3(0, 0.03, 0)), Vector3(0.05, 0.05, 0.05), accent, 1, 0.2)
	_mesh(tail, tk)


func _add_eyes(parent: Node3D, pos: Vector3, r: float, pupil: Color) -> void:
	for sx in [-1.0, 1.0]:
		var e := _pivot(parent, Vector3(sx * pos.x, pos.y, pos.z))
		var ek := MeshKit.new()
		ek.jitter = 0.0
		ek.add_blob(Transform3D(), Vector3(r * 0.85, r, r * 0.55), Color(1, 1, 1), 1, 0.0)
		ek.add_blob(MeshKit.xf_at(Vector3(0, -r * 0.08, r * 0.32)), Vector3(r * 0.58, r * 0.7, r * 0.35), pupil, 1, 0.0)
		ek.add_blob(MeshKit.xf_at(Vector3(r * 0.2, r * 0.25, r * 0.6)), Vector3(r * 0.2, r * 0.2, r * 0.1), Color(1, 1, 1), 0, 0.0)
		_mesh(e, ek)
		eyes.append(e)
		# a small brow above each eye carries most of the emotion
		var lift := 0.92 if species == "snootle" else 1.22
		var b := _pivot(parent, Vector3(sx * pos.x, pos.y + r * lift, pos.z + (r * 0.25 if species == "snootle" else -r * 0.05)))
		var bk := MeshKit.new()
		bk.jitter = 0.0
		bk.add_blob(Transform3D(), Vector3(r * 0.85, r * 0.2, r * 0.3), _brow_col, 1, 0.0)
		_mesh(b, bk)
		b.set_meta("base_y", b.position.y)
		brows.append(b)


func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.position = pos
	parent.add_child(p)
	return p


func _mesh(parent: Node3D, k: MeshKit) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(Materials.world())
	parent.add_child(mi)
	return mi


func _make_tears() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.emitting = false
	p.amount = 16
	p.lifetime = 1.1
	p.position = Vector3(0, 0.05, 0.3)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINTS
	pm.emission_point_count = 2
	var img := Image.create(2, 1, false, Image.FORMAT_RGBF)
	var ex := absf(eyes[0].position.x) if not eyes.is_empty() else 0.15
	img.set_pixel(0, 0, Color(-ex, -0.05, 0.0))
	img.set_pixel(1, 0, Color(ex, -0.05, 0.0))
	pm.emission_point_texture = ImageTexture.create_from_image(img)
	pm.direction = Vector3(0, -1, 0.4)
	pm.spread = 15.0
	pm.initial_velocity_min = 0.1
	pm.initial_velocity_max = 0.3
	pm.gravity = Vector3(0, -2.0, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.0
	p.process_material = pm
	var drop := SphereMesh.new()
	drop.radius = 0.025
	drop.height = 0.06
	drop.radial_segments = 6
	drop.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.6, 0.85, 1.0, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.4, 0.6, 0.8)
	mat.roughness = 0.1
	drop.material = mat
	p.draw_pass_1 = drop
	return p


func cry(on: bool) -> void:
	tears.emitting = on


func express(kind: String, seconds := 1.6) -> void:
	expression = kind
	_expr_t = seconds


# --- animation --------------------------------------------------------------
## walk_amount 0..1. Returns true on a footfall.
func animate(delta: float, walk_amount: float) -> bool:
	_t += delta
	walk = move_toward(walk, walk_amount, delta * 4.0)
	for p in ["sleep", "sit", "eat", "play", "happy", "sad", "groom", "beg"]:
		var w: float = _pose_w.get(p, 0.0)
		_pose_w[p] = move_toward(w, 1.0 if pose == p else 0.0, delta * 3.5)
	var sleep: float = _pose_w["sleep"]
	var sit: float = maxf(_pose_w["sit"], _pose_w["beg"])
	var eat: float = _pose_w["eat"]
	var play: float = _pose_w["play"]
	var happy: float = _pose_w["happy"]
	var sad: float = _pose_w["sad"]
	var groom: float = _pose_w["groom"]
	var beg: float = _pose_w["beg"]
	talk = maxf(0.0, talk - delta * 2.5)
	var cadence: float = {"hop": 8.5, "waddle": 10.0, "stomp": 6.0}.get(gait, 8.0) / sqrt(maxf(size, 0.3))
	var prev := _phase
	if walk > 0.02:
		_phase += delta * cadence * (0.35 + walk * 0.65)
	var s := sin(_phase)
	var breathe := sin(_t * lerpf(2.4, 1.1, sleep))
	var y := body_base_y
	var rx := 0.0
	var rz := 0.0
	var ry := 0.0
	var sq := 1.0
	match gait:
		"hop":
			var h := absf(s)
			y += h * 0.17 * walk
			sq = 1.0 + (0.12 - h * 0.2) * walk
			for i in legs.size():
				legs[i].rotation.x = -0.6 * h * walk
			for i in wings.size():
				wings[i].rotation.z = (1.0 if i == 0 else -1.0) * (-0.2 - h * 0.9 * walk - play * absf(sin(_t * 14.0)) * 0.8)
		"waddle":
			y += absf(cos(_phase)) * 0.03 * walk
			rz = s * 0.14 * walk
			for i in legs.size():
				var diag := 1.0 if (i == 0 or i == 3) else -1.0
				legs[i].rotation.x = s * 0.6 * walk * diag
		"stomp":
			y += absf(cos(_phase)) * 0.05 * walk
			rz = s * 0.06 * walk
			for i in legs.size():
				var diag := 1.0 if (i == 0 or i == 3) else -1.0
				legs[i].rotation.x = s * 0.45 * walk * diag
	# poses
	y = lerpf(y, body_base_y * 0.62, sleep)
	y = lerpf(y, body_base_y * 0.85, sit)
	y += absf(sin(_t * 9.0)) * 0.14 * happy + absf(sin(_t * 7.0)) * 0.1 * play + absf(sin(_t * 5.0)) * 0.03 * beg
	ry = sin(_t * 4.0) * 0.5 * play
	rz += sin(_t * 3.0) * 0.08 * groom
	rx += 0.12 * sad
	body.position.y = y
	body.rotation = Vector3(rx, ry, rz)
	if gait == "hop":
		for i in legs.size():
			legs[i].position.y = _leg_base[i].y + maxf(0.0, y - body_base_y)
	var b := breathe * lerpf(0.015, 0.035, sleep)
	body.scale = Vector3((1.0 + b) / sqrt(sq), (1.0 - b * 0.5) * sq, (1.0 + b) / sqrt(sq))
	for i in legs.size():
		legs[i].rotation.x = lerpf(legs[i].rotation.x, -1.0 if gait != "hop" else -0.9, sleep * (0.6 if gait == "stomp" else 1.0))
	# head: look-around, nod while eating, droop when sad or sleepy
	var nod := (0.45 + sin(_t * 9.0) * 0.22) * eat
	var hx := nod + 0.3 * sleep + 0.28 * sad - 0.25 * beg - 0.12 * happy
	head.rotation.x = lerpf(head.rotation.x, hx, clampf(delta * 6.0, 0.0, 1.0))
	head.rotation.y = lerp_angle(head.rotation.y, clampf(look_yaw, -0.9, 0.9) * (1.0 - sleep) * (1.0 - eat) + sin(_t * 0.5) * 0.15 * (1.0 - walk), clampf(delta * 3.0, 0.0, 1.0))
	head.rotation.z = sin(_t * 1.3) * 0.05 + 0.15 * beg * sin(_t * 3.0)
	# ears / crest: perk up when happy, droop when sad
	var perk := clampf((mood + 1.0) * 0.5, 0.0, 1.0)
	for i in ears.size():
		var side := 1.0 if i == 0 else -1.0
		var base: Vector3 = _ear_base[i]
		var flap := sin(_t * 11.0 + i) * 0.25 * (happy + play)
		ears[i].rotation = base + Vector3(-0.35 * (1.0 - perk) - 0.2 * sleep, 0, side * (0.5 * (1.0 - perk) + flap))
	if tail:
		tail.rotation.y = sin(_t * (3.0 + 8.0 * happy + 6.0 * play)) * (0.15 + 0.5 * maxf(happy, play) + 0.3 * walk)
		tail.rotation.x = -0.3 * sad + 0.2 * happy
	if top and species == "moomph":
		top.rotation.z = sin(_t * 1.7) * 0.12 + s * 0.15 * walk
		top.rotation.x = 0.25 * sad + 0.15 * sleep
	# eyes: blink, close in sleep, squint happily, droop when sad
	_blink -= delta
	var open := 1.0
	if _blink < 0.12:
		open = 0.12
	if _blink < 0.0:
		_blink = _rng.randf_range(1.8, 4.5)
	open = minf(open, lerpf(1.0, 0.08, sleep))
	open = minf(open, lerpf(1.0, 0.32, maxf(happy, groom) * 0.9))
	_expr_t -= delta
	_expr_w = move_toward(_expr_w, 1.0 if _expr_t > 0.0 else 0.0, delta * 6.0)
	if _expr_w <= 0.0:
		expression = ""
	var mis := _expr_w if expression == "mischief" else 0.0
	var dis := _expr_w if expression == "disgust" else 0.0
	var sur := _expr_w if expression == "surprise" else 0.0
	open = minf(open, lerpf(1.0, 0.45, mis))
	open = minf(open, lerpf(1.0, 0.2, dis))
	if sur > 0.0 and _blink >= 0.12:
		open = lerpf(open, 1.2, sur)
	for i in eyes.size():
		eyes[i].scale.y = open
		eyes[i].rotation.z = (0.3 if i == 0 else -0.3) * sad
	# brows: inner ends up when sad, down for mischief and disgust, raised
	# when happy or surprised (i == 0 is the creature's right-hand eye)
	for i in brows.size():
		var side := 1.0 if i == 0 else -1.0
		var tilt := 0.45 * sad - 0.4 * mis - 0.5 * dis + 0.08 * happy
		brows[i].rotation.z = side * tilt
		var by: float = brows[i].get_meta("base_y", brows[i].position.y)
		brows[i].position.y = by + (0.03 * happy + 0.06 * sur - 0.02 * mis - 0.02 * dis - 0.03 * sleep) * (1.0 if species != "moomph" else 1.3)
		brows[i].scale = Vector3.ONE * (1.0 - 0.4 * sleep)
	if mis > 0.0:
		head.rotation.z += sin(_t * 7.0) * 0.08 * mis
	if mouth:
		var m := maxf(talk, eat * absf(sin(_t * 9.0)))
		mouth.scale = Vector3(1.0 + m * 0.2, 1.0 + m * 1.4, 1.0 + m * 0.1)
		if species == "snootle":
			mouth.scale = Vector3.ONE * (1.0 + talk * 0.25)
	return walk > 0.2 and signf(sin(prev)) != signf(s)
