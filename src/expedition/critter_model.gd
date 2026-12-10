class_name CritterModel
extends Node3D
## Small wild animals that live only out on expeditions and are never
## raised at home:
##   bristlepuff - a round, prickly little forager with a twitchy nose
##   lumikin     - a soft cave moth-bunny with glowing ears and tail
## Same small interface as CreatureModel (pose, mood, animate) so wild
## creatures can drive either.

const KINDS := {
	"bristlepuff": {"name": "Bristlepuff", "blurb": "A prickly little forager. Loves berries, hates hurry."},
	"lumikin": {"name": "Lumikin", "blurb": "A cave moth-bunny whose ears glow when it's content."},
}

var kind := "bristlepuff"
var pose := "idle"
var mood := 0.0
var size := 1.0
var body: Node3D
var head: Node3D
var ears: Array[Node3D] = []
var legs: Array[Node3D] = []
var emote_anchor: Node3D
var _t := 0.0
var _walk := 0.0
var _phase := 0.0
var _hop := 0.0
var _leg_base: Array[Vector3] = []
var _rng := RandomNumberGenerator.new()


static func display_name(k: String) -> String:
	return str(KINDS.get(k, {}).get("name", k.capitalize()))


func build(k: String, seed_value: int) -> void:
	kind = k
	_rng.seed = seed_value
	body = Node3D.new()
	add_child(body)
	head = Node3D.new()
	body.add_child(head)
	if kind == "lumikin":
		_build_lumikin()
	else:
		_build_bristlepuff()
	emote_anchor = Node3D.new()
	emote_anchor.position = Vector3(0, 0.75, 0)
	add_child(emote_anchor)


func _mesh(parent: Node3D, k: MeshKit, glow := false) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(Materials.emissive() if glow else Materials.world())
	parent.add_child(mi)


func _eyes(k: MeshKit, y: float, z: float, x: float, r: float) -> void:
	for sx in [-1.0, 1.0]:
		k.add_blob(MeshKit.xf_at(Vector3(sx * x, y, z)), Vector3(r, r * 1.15, r * 0.6), Color(0.1, 0.08, 0.08), 1, 0.0)
		k.add_blob(MeshKit.xf_at(Vector3(sx * x + r * 0.3, y + r * 0.4, z + r * 0.45)), Vector3.ONE * r * 0.3, Color(1, 1, 1), 0, 0.0)


func _build_bristlepuff() -> void:
	var col := Color.from_hsv(_rng.randf_range(0.06, 0.1), 0.45, _rng.randf_range(0.5, 0.62))
	var belly := Color(0.95, 0.86, 0.72)
	body.position.y = 0.2
	var k := MeshKit.new()
	k.add_blob(Transform3D(), Vector3(0.24, 0.19, 0.26), col, 2, 0.08, 3, 0.0, 0.3, func(n: Vector3, _w: Vector3) -> Color:
		return belly if n.z > 0.55 and n.y < 0.3 else col)
	# soft bristles
	for i in 26:
		var u := _rng.randf() * TAU
		var v := _rng.randf_range(-0.2, 1.0)
		var n := Vector3(cos(u) * sqrt(1.0 - v * v), v, sin(u) * sqrt(1.0 - v * v))
		if n.z > 0.55 and n.y < 0.5:
			continue
		var base := Vector3(n.x * 0.22, n.y * 0.17, n.z * 0.24)
		k.add_stick(base, base + (n + Vector3(0, 0, -0.5)).normalized() * 0.11, 0.03, 0.004, col.darkened(0.25).lerp(Color(0.95, 0.9, 0.8), float(i % 4 == 0) * 0.6), 4)
	_mesh(body, k)
	head.position = Vector3(0, -0.02, 0.2)
	var h := MeshKit.new()
	h.add_blob(MeshKit.xf_at(Vector3(0, 0, 0.06)), Vector3(0.09, 0.08, 0.1), belly, 1, 0.05)
	h.add_blob(MeshKit.xf_at(Vector3(0, 0.0, 0.16)), Vector3(0.03, 0.03, 0.03), Color(0.2, 0.12, 0.12), 1, 0.0)
	_eyes(h, 0.05, 0.1, 0.055, 0.022)
	for sx in [-1.0, 1.0]:
		h.add_blob(MeshKit.xf_at(Vector3(sx * 0.075, 0.0, 0.11)), Vector3(0.02, 0.012, 0.01), Color(0.98, 0.6, 0.58), 0, 0.0)
	_mesh(head, h)
	for sx in [-1.0, 1.0]:
		var ear := Node3D.new()
		ear.position = Vector3(sx * 0.12, 0.13, 0.12)
		body.add_child(ear)
		var e := MeshKit.new()
		e.add_blob(Transform3D(), Vector3(0.035, 0.04, 0.02), belly.darkened(0.1), 1, 0.0)
		_mesh(ear, e)
		ears.append(ear)
		for fz in [-1.0, 1.0]:
			var leg := Node3D.new()
			leg.position = Vector3(sx * 0.12, 0.05, fz * 0.1)
			add_child(leg)
			var l := MeshKit.new()
			l.add_blob(MeshKit.xf_at(Vector3(0, -0.02, 0.02)), Vector3(0.04, 0.035, 0.05), col.darkened(0.35), 1, 0.0)
			_mesh(leg, l)
			legs.append(leg)


func _build_lumikin() -> void:
	var col := Color.from_hsv(_rng.randf_range(0.6, 0.72), 0.25, 0.92)
	var glow := Color.from_hsv(_rng.randf_range(0.45, 0.55), 0.55, 1.0)
	body.position.y = 0.26
	var k := MeshKit.new()
	k.add_blob(Transform3D(), Vector3(0.2, 0.2, 0.22), col, 2, 0.06, 5, 0.0, 0.25)
	k.add_blob(MeshKit.xf_at(Vector3(0, -0.02, 0.13)), Vector3(0.14, 0.13, 0.1), Color(1, 0.98, 1), 1, 0.05)
	_mesh(body, k)
	head.position = Vector3(0, 0.05, 0.16)
	var h := MeshKit.new()
	_eyes(h, 0.03, 0.05, 0.075, 0.035)
	h.add_blob(MeshKit.xf_at(Vector3(0, -0.03, 0.08)), Vector3(0.018, 0.012, 0.01), Color(0.9, 0.5, 0.6), 0, 0.0)
	_mesh(head, h)
	# glowing antenna-ears and a soft wing pair
	for sx in [-1.0, 1.0]:
		var ear := Node3D.new()
		ear.position = Vector3(sx * 0.08, 0.17, 0.05)
		ear.rotation = Vector3(-0.3, 0, sx * -0.35)
		body.add_child(ear)
		var e := MeshKit.new()
		var g := glow
		g.a = 0.0
		e.add_stick(Vector3.ZERO, Vector3(0, 0.2, 0), 0.012, 0.008, g, 4)
		var g2 := glow
		g2.a = 0.85
		e.add_blob(MeshKit.xf_at(Vector3(0, 0.22, 0)), Vector3(0.04, 0.07, 0.025), g2, 1, 0.0)
		_mesh(ear, e, true)
		ears.append(ear)
		var wing := Node3D.new()
		wing.position = Vector3(sx * 0.15, 0.08, -0.06)
		wing.rotation = Vector3(0, sx * 0.5, sx * -0.6)
		body.add_child(wing)
		var w := MeshKit.new()
		var wc := col.lerp(glow, 0.3)
		wc.a = 0.2
		w.add_blob(MeshKit.xf_at(Vector3(sx * 0.12, 0.04, 0)), Vector3(0.14, 0.1, 0.012), wc, 1, 0.0)
		_mesh(wing, w, true)
		ears.append(wing)
	var tk := MeshKit.new()
	var tg := glow
	tg.a = 0.9
	tk.add_blob(MeshKit.xf_at(Vector3(0, -0.05, -0.2)), Vector3(0.06, 0.06, 0.06), tg, 1, 0.0)
	_mesh(body, tk, true)
	for sx in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(sx * 0.1, 0.06, 0.04)
		add_child(leg)
		var l := MeshKit.new()
		l.add_blob(MeshKit.xf_at(Vector3(0, -0.03, 0.02)), Vector3(0.045, 0.035, 0.06), col.darkened(0.1), 1, 0.0)
		_mesh(leg, l)
		legs.append(leg)


## Returns true on a footfall (for a patter sound).
func animate(delta: float, walk_amount: float) -> bool:
	_t += delta
	_walk = move_toward(_walk, walk_amount, delta * 4.0)
	var step := false
	var prev := _phase
	_phase += delta * (11.0 if kind == "bristlepuff" else 7.0) * _walk
	if floor(prev / PI) != floor(_phase / PI) and _walk > 0.2:
		step = true
	var breath := sin(_t * 2.4) * 0.015
	var hop := absf(sin(_phase)) * 0.06 * _walk
	if kind == "lumikin":
		hop += (0.5 + 0.5 * sin(_t * 1.6)) * 0.04
	var y := 0.2 if kind == "bristlepuff" else 0.26
	match pose:
		"sleep":
			body.position.y = lerpf(body.position.y, y - 0.06, delta * 3.0)
			body.scale = body.scale.lerp(Vector3(1.1, 0.85 + breath * 2.0, 1.05), delta * 3.0)
			head.rotation.x = lerpf(head.rotation.x, 0.4, delta * 3.0)
		"eat":
			body.position.y = lerpf(body.position.y, y - 0.02, delta * 4.0)
			head.rotation.x = 0.45 + sin(_t * 12.0) * 0.08
			body.scale = body.scale.lerp(Vector3.ONE, delta * 4.0)
		"happy", "play":
			_hop += delta * 9.0
			body.position.y = y + absf(sin(_hop)) * 0.12
			body.rotation.z = sin(_hop * 0.5) * 0.15
			head.rotation.x = lerpf(head.rotation.x, -0.2, delta * 4.0)
			body.scale = body.scale.lerp(Vector3.ONE, delta * 4.0)
		_:
			body.position.y = lerpf(body.position.y, y + hop + breath, clampf(delta * 12.0, 0.0, 1.0))
			body.rotation.z = lerpf(body.rotation.z, 0.0, delta * 4.0)
			head.rotation.x = lerpf(head.rotation.x, sin(_t * 0.7) * 0.1, delta * 3.0)
			body.scale = body.scale.lerp(Vector3(1.0 + breath, 1.0 - breath, 1.0), delta * 4.0)
	for i in ears.size():
		var e := ears[i]
		e.rotation.x = sin(_t * 3.0 + i) * (0.15 + 0.2 * maxf(mood, 0.0)) - (0.3 if kind == "lumikin" and i % 2 == 0 else 0.0)
	if _leg_base.size() != legs.size():
		_leg_base.clear()
		for l in legs:
			_leg_base.append(l.position)
	for i in legs.size():
		legs[i].position = _leg_base[i] + Vector3(0, maxf(0.0, sin(_phase + PI * i)) * 0.03 * _walk, sin(_phase + PI * i) * 0.04 * _walk)
	return step


func express(_k: String, _s := 1.6) -> void:
	pass
