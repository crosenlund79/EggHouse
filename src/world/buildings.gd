class_name Buildings
extends RefCounted
## Cottage, greenhouse and well. Each builder returns a Node3D positioned on
## the homestead with meshes and simple colliders.

const L := preload("res://src/world/layout.gd")
const U := preload("res://src/world/build_util.gd")


# ---------------------------------------------------------------- cottage
static func cottage(fader: OcclusionFader) -> Node3D:
	var root := Node3D.new()
	root.name = "Cottage"
	root.position = L.COTTAGE
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var k := MeshKit.new()
	var glow := MeshKit.new()
	var W := 5.2
	var D := 4.2
	var hw := W * 0.5
	var hd := D * 0.5
	var wall_top := 2.6
	var ridge := 4.45
	# stone plinth with knobbly stones
	k.add_box(MeshKit.xf_at(Vector3(0, 0.16, 0)), Vector3(W + 0.35, 0.34, D + 0.35), U.STONE_DARK, 0.06)
	for side in 4:
		var count := 14 if side < 2 else 11
		for i in count:
			var t := (float(i) + 0.5) / count - 0.5
			var p := Vector3()
			var yaw := 0.0
			match side:
				0: p = Vector3(t * (W + 0.3), 0.17, hd + 0.17)
				1: p = Vector3(t * (W + 0.3), 0.17, -hd - 0.17)
				2:
					p = Vector3(hw + 0.17, 0.17, t * (D + 0.3))
					yaw = PI * 0.5
				3:
					p = Vector3(-hw - 0.17, 0.17, t * (D + 0.3))
					yaw = PI * 0.5
			if side == 0 and absf(p.x) < 0.75:
				continue
			k.add_box(MeshKit.xf_at(p, yaw + rng.randf_range(-0.05, 0.05)), Vector3(0.36 + rng.randf() * 0.06, 0.26 + rng.randf() * 0.06, 0.12), U.vary(U.STONE, rng, 0.07), 0.05)
	# plaster walls
	k.add_box(MeshKit.xf_at(Vector3(0, 1.45, 0)), Vector3(W, 2.3, D), U.PLASTER, 0.05)
	# timber frame
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.add_box(MeshKit.xf_at(Vector3(sx * hw, 1.45, sz * hd)), Vector3(0.22, 2.36, 0.22), U.WOOD_DARK, 0.03)
	for sz in [-1.0, 1.0]:
		k.add_box(MeshKit.xf_at(Vector3(0, wall_top - 0.06, sz * (hd + 0.02))), Vector3(W + 0.1, 0.18, 0.12), U.WOOD_DARK, 0.03)
		k.add_box(MeshKit.xf_at(Vector3(0, 0.38, sz * (hd + 0.02))), Vector3(W + 0.1, 0.14, 0.12), U.WOOD_DARK, 0.03)
	for sx in [-1.0, 1.0]:
		k.add_box(MeshKit.xf_at(Vector3(sx * (hw + 0.02), wall_top - 0.06, 0)), Vector3(0.12, 0.18, D + 0.1), U.WOOD_DARK, 0.03)
		k.add_box(MeshKit.xf_at(Vector3(sx * (hw + 0.02), 0.38, 0)), Vector3(0.12, 0.14, D + 0.1), U.WOOD_DARK, 0.03)
		# diagonal braces on the gable walls
		for sz in [-1.0, 1.0]:
			k.add_stick(Vector3(sx * (hw + 0.04), 0.45, sz * (hd - 0.15)), Vector3(sx * (hw + 0.04), 1.4, sz * (hd - 1.0)), 0.06, 0.06, U.WOOD_DARK, 4)
		k.add_box(MeshKit.xf_at(Vector3(sx * (hw + 0.03), 1.45, 0.0)), Vector3(0.1, 2.2, 0.16), U.WOOD_DARK, 0.02)
	# front posts beside the door
	for sx in [-0.72, 0.72]:
		k.add_box(MeshKit.xf_at(Vector3(sx, 1.45, hd + 0.03)), Vector3(0.16, 2.2, 0.1), U.WOOD_DARK, 0.02)
	# gables
	for sx in [-1.0, 1.0]:
		var x: float = sx * hw
		var a := Vector3(x, wall_top, -hd)
		var b := Vector3(x, wall_top, hd)
		var c := Vector3(x, ridge - 0.15, 0)
		if sx > 0:
			k.add_tri(Transform3D(), a, c, b, U.PLASTER)
		else:
			k.add_tri(Transform3D(), a, b, c, U.PLASTER)
		k.add_box(MeshKit.xf_at(Vector3(x + sx * 0.03, (wall_top + ridge) * 0.5 - 0.1, 0)), Vector3(0.1, ridge - wall_top - 0.2, 0.14), U.WOOD_DARK, 0.02)
		# round attic window
		var wxf := Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(x + sx * 0.04, 3.45, 0.75))
		k.add_torus(wxf, 0.26, 0.05, U.TEAL_DARK, 16, 5)
		glow.add_cylinder(wxf * Transform3D(Basis(), Vector3(0, -0.02, 0)), 0.24, 0.24, 0.04, 14, U.WINDOW_GLOW)
	# roof base + terracotta tiles
	var over := 0.55
	var run := hd + over
	var rise := (ridge - 2.42)
	var slope := atan2(rise, run)
	var length := sqrt(run * run + rise * rise)
	var roof_w := W + 0.9
	var roof_k := MeshKit.new()
	for sz in [-1.0, 1.0]:
		var mid := Vector3(0, ridge - rise * 0.5, sz * run * 0.5)
		var basis := Basis(Vector3.RIGHT, slope * sz)
		var rxf := Transform3D(basis, mid)
		roof_k.add_box(rxf, Vector3(roof_w, 0.16, length + 0.05), U.WOOD_DARK, 0.04)
		var rows := 10
		for r in rows:
			var zz := -length * 0.5 + (float(r) + 0.5) / rows * length
			var tiles := 18
			var off := 0.5 if r % 2 == 1 else 0.0
			for t in tiles:
				var xx := -roof_w * 0.5 + (float(t) + 0.5 + off * 0.5) / tiles * roof_w
				if xx > roof_w * 0.5 - 0.1:
					continue
				var col := U.vary(U.TERRACOTTA, rng, 0.06)
				if rng.randf() < 0.08:
					col = col.lerp(Color(0.6, 0.5, 0.4), 0.4)
				var txf := rxf * Transform3D(Basis(Vector3.RIGHT, 0.12 * sz), Vector3(xx, 0.13, zz * sz))
				roof_k.add_box(txf, Vector3(roof_w / tiles - 0.025, 0.07, length / rows + 0.1), col, 0.03)
	# ridge cap
	roof_k.add_lathe(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(roof_w * 0.5 + 0.05, ridge + 0.05, 0)), [Vector2(0.14, 0), Vector2(0.15, roof_w * 0.5), Vector2(0.14, roof_w + 0.1)], 10, U.TERRACOTTA.darkened(0.1), Callable(), true, true)
	# chimney
	var ch := Vector3(1.6, 0, 0.75)
	roof_k.add_box(MeshKit.xf_at(Vector3(ch.x, 4.0, ch.z)), Vector3(0.7, 2.0, 0.7), U.STONE, 0.05)
	for i in 6:
		roof_k.add_box(MeshKit.xf_at(Vector3(ch.x + rng.randf_range(-0.2, 0.2), 3.6 + i * 0.27, ch.z + 0.36), rng.randf_range(-0.05, 0.05)), Vector3(0.3, 0.16, 0.05), U.vary(U.STONE_DARK, rng), 0.03)
	roof_k.add_box(MeshKit.xf_at(Vector3(ch.x, 5.05, ch.z)), Vector3(0.85, 0.14, 0.85), U.STONE_DARK, 0.04)
	roof_k.add_cylinder(MeshKit.xf_at(Vector3(ch.x, 5.1, ch.z)), 0.14, 0.13, 0.22, 10, U.TERRACOTTA.darkened(0.2))
	root.set_meta("chimney_top", L.COTTAGE + Vector3(ch.x, 5.35, ch.z))
	# front door
	var dz := hd + 0.06
	k.add_box(MeshKit.xf_at(Vector3(0, 1.17, dz)), Vector3(1.0, 1.7, 0.1), U.TEAL, 0.03)
	k.add_lathe(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 2.02, dz - 0.05)), [Vector2(0.5, 0), Vector2(0.5, 0.1)], 16, U.TEAL, Callable(), true, true)
	for i in 4:
		k.add_box(MeshKit.xf_at(Vector3(-0.36 + i * 0.24, 1.2, dz + 0.055)), Vector3(0.02, 1.5, 0.01), U.TEAL_DARK, 0.0)
	k.add_blob(MeshKit.xf_at(Vector3(0.36, 1.2, dz + 0.08)), Vector3(0.045, 0.045, 0.045), Color(0.85, 0.68, 0.3), 1, 0.0)
	k.add_torus(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 2.02, dz + 0.02)), 0.55, 0.06, U.WOOD_DARK, 16, 5, PI)
	# door step
	k.add_box(MeshKit.xf_at(Vector3(0, 0.12, hd + 0.5)), Vector3(1.5, 0.24, 0.6), U.STONE, 0.06)
	# windows: front (two), back (two), sides (one each)
	var wins := [
		[Vector3(-1.6, 1.55, hd), 0.0], [Vector3(1.6, 1.55, hd), 0.0],
		[Vector3(-1.4, 1.55, -hd), PI], [Vector3(1.4, 1.55, -hd), PI],
		[Vector3(hw, 1.55, -0.9), PI * 0.5], [Vector3(-hw, 1.55, -0.9), -PI * 0.5]]
	for w in wins:
		_window(k, glow, Transform3D(Basis(Vector3.UP, w[1]), w[0]), rng)
	# props by the door
	_bench(k, Transform3D(Basis(), Vector3(-1.75, 0, hd + 0.65)))
	U.pot(k, Vector3(0.95, 0.0, hd + 0.45), 0.34)
	U.leafy(k, Vector3(0.95, 0.38, hd + 0.45), 0.35, rng, Color(0.42, 0.6, 0.28))
	U.pot(k, Vector3(-0.95, 0.0, hd + 0.5), 0.28, Color(0.86, 0.55, 0.38))
	_flowers_on(k, Vector3(-0.95, 0.3, hd + 0.5), 0.2, rng, Color(0.95, 0.5, 0.6))
	# lantern by the door
	k.add_box(MeshKit.xf_at(Vector3(0.75, 2.15, dz + 0.12)), Vector3(0.05, 0.05, 0.22), U.IRON, 0.0)
	k.add_lathe(MeshKit.xf_at(Vector3(0.75, 1.88, dz + 0.24)), [Vector2(0.07, 0), Vector2(0.09, 0.05), Vector2(0.09, 0.2), Vector2(0.11, 0.22), Vector2(0.0, 0.3)], 6, U.IRON, Callable(), true, false)
	glow.add_blob(MeshKit.xf_at(Vector3(0.75, 1.99, dz + 0.24)), Vector3(0.065, 0.09, 0.065), Color(1.0, 0.8, 0.45, 1.0), 1, 0.0)
	# wood pile on the east side
	for row in 3:
		for i in 7 - row:
			var lp := Vector3(hw + 0.55, 0.14 + row * 0.24, -1.4 + (i + row * 0.5) * 0.25)
			var lxf := Transform3D(Basis(Vector3.FORWARD, PI * 0.5) * Basis(Vector3.UP, rng.randf() * TAU), lp + Vector3(-0.35, 0, 0))
			k.add_lathe(lxf, [Vector2(0.11, 0), Vector2(0.115, 0.7)], 8, U.vary(U.WOOD, rng, 0.08), func(t: float, y: float, a: float) -> Color: return Color(0.82, 0.68, 0.48) if (t < 0.02 or t > 0.98) else U.WOOD, true, true)
	# rain barrel
	var bx := Transform3D(Basis(), Vector3(-hw - 0.5, 0, hd - 0.3))
	k.add_lathe(bx, [Vector2(0.32, 0), Vector2(0.38, 0.4), Vector2(0.32, 0.8)], 14, U.WOOD, Callable(), true, false)
	k.add_torus(bx * Transform3D(Basis(), Vector3(0, 0.15, 0)), 0.355, 0.018, U.IRON, 16, 4)
	k.add_torus(bx * Transform3D(Basis(), Vector3(0, 0.65, 0)), 0.355, 0.018, U.IRON, 16, 4)
	k.add_cylinder(bx * Transform3D(Basis(), Vector3(0, 0.7, 0)), 0.3, 0.3, 0.01, 14, Color(0.35, 0.55, 0.6))
	var walls := U.mesh_node(root, k, Materials.world(), "Walls")
	var roof := U.mesh_node(root, roof_k, Materials.world(), "Roof")
	U.mesh_node(root, glow, Materials.emissive(), "Glow")
	if fader:
		fader.register(roof, L.COTTAGE + Vector3(0, 3.5, 0), 4.0)
		fader.register(walls, L.COTTAGE + Vector3(0, 1.5, 0), 3.6)
	var light := OmniLight3D.new()
	light.position = Vector3(0.75, 1.95, dz + 0.45)
	light.light_color = Color(1.0, 0.75, 0.45)
	light.light_energy = 0.6
	light.omni_range = 2.5
	root.add_child(light)
	var body := U.static_body(root)
	U.box_collider(body, MeshKit.xf_at(Vector3(0, 1.4, 0)), Vector3(W + 0.35, 2.8, D + 0.35))
	U.box_collider(body, MeshKit.xf_at(Vector3(0, 0.12, hd + 0.5)), Vector3(1.5, 0.24, 0.6))
	U.box_collider(body, MeshKit.xf_at(Vector3(hw + 0.55, 0.4, -0.6)), Vector3(0.8, 0.8, 1.9))
	U.cylinder_collider(body, Vector3(-hw - 0.5, 0, hd - 0.3), 0.4, 0.8)
	U.box_collider(body, MeshKit.xf_at(Vector3(-1.75, 0.3, hd + 0.65)), Vector3(1.3, 0.6, 0.45))
	return root


static func _window(k: MeshKit, glow: MeshKit, xf: Transform3D, rng: RandomNumberGenerator) -> void:
	var z := 0.06
	k.add_box(xf * MeshKit.xf_at(Vector3(0, 0, z)), Vector3(0.95, 1.0, 0.08), U.WOOD_DARK, 0.03)
	glow.add_box(xf * MeshKit.xf_at(Vector3(0, 0, z + 0.035)), Vector3(0.78, 0.83, 0.04), U.WINDOW_GLOW, 0.0)
	k.add_box(xf * MeshKit.xf_at(Vector3(0, 0, z + 0.07)), Vector3(0.05, 0.85, 0.03), U.WOOD_DARK, 0.0)
	k.add_box(xf * MeshKit.xf_at(Vector3(0, 0.05, z + 0.07)), Vector3(0.8, 0.05, 0.03), U.WOOD_DARK, 0.0)
	# shutters, slightly ajar
	for sx in [-1.0, 1.0]:
		var hinge := Vector3(sx * 0.48, 0, z + 0.02)
		var sxf := xf * Transform3D(Basis(Vector3.UP, sx * 0.35), hinge) * MeshKit.xf_at(Vector3(sx * 0.2, 0, 0.02))
		k.add_box(sxf, Vector3(0.38, 1.0, 0.05), U.TEAL, 0.02)
		for i in 4:
			k.add_box(sxf * MeshKit.xf_at(Vector3(0, -0.36 + i * 0.24, 0.03)), Vector3(0.3, 0.04, 0.02), U.TEAL_DARK, 0.0)
	# flower box
	k.add_box(xf * MeshKit.xf_at(Vector3(0, -0.6, z + 0.16)), Vector3(1.0, 0.2, 0.26), U.WOOD, 0.03)
	_flowers_on(k, xf * Vector3(0, -0.5, z + 0.16), 0.42, rng, [Color(0.95, 0.42, 0.5), Color(0.98, 0.82, 0.35), Color(0.75, 0.55, 0.95)][rng.randi() % 3], 0.1)


static func _flowers_on(k: MeshKit, center: Vector3, spread: float, rng: RandomNumberGenerator, col: Color, depth := 0.2) -> void:
	for i in 7:
		var p := center + Vector3(rng.randf_range(-spread, spread), rng.randf_range(0.0, 0.12), rng.randf_range(-depth, depth) * 0.5)
		k.add_blob(MeshKit.xf_at(p), Vector3(0.09, 0.07, 0.09), U.vary(U.LEAF, rng), 1, 0.3, i)
		k.add_blob(MeshKit.xf_at(p + Vector3(0, 0.08, 0)), Vector3(0.055, 0.04, 0.055), U.vary(col, rng, 0.05), 1, 0.2, i + 3)


static func _bench(k: MeshKit, xf: Transform3D) -> void:
	k.add_box(xf * MeshKit.xf_at(Vector3(0, 0.45, 0)), Vector3(1.2, 0.08, 0.38), U.WOOD_LIGHT, 0.03)
	for sx in [-0.5, 0.5]:
		k.add_box(xf * MeshKit.xf_at(Vector3(sx, 0.22, 0)), Vector3(0.08, 0.44, 0.32), U.WOOD, 0.02)
	k.add_box(xf * MeshKit.xf_at(Vector3(0, 0.75, -0.17), 0.0, Vector3.ONE, Vector3(-0.15, 0, 0)), Vector3(1.2, 0.22, 0.05), U.WOOD_LIGHT, 0.02)


# ------------------------------------------------------------- greenhouse
static func greenhouse(fader: OcclusionFader) -> Node3D:
	var root := Node3D.new()
	root.name = "Greenhouse"
	root.position = L.GREENHOUSE
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var W := L.GREENHOUSE_SIZE.x
	var D := L.GREENHOUSE_SIZE.y
	var hw := W * 0.5
	var hd := D * 0.5
	var eave := 2.5
	var ridge := 3.75
	var knee := 0.45
	var door_hw := 1.15
	var frame := MeshKit.new()
	var glass := MeshKit.new()
	glass.jitter = 0.0
	var inner := MeshKit.new()
	var fcol := Color(0.93, 0.97, 0.94)
	var brick := Color(0.74, 0.42, 0.32)
	# brick floor
	inner.add_box(MeshKit.xf_at(Vector3(0, 0.0, 0)), Vector3(W, 0.06, D), Color(0.6, 0.38, 0.3), 0.0)
	for zi in 14:
		for xi in 14:
			var bx := -hw + 0.2 + xi * 0.385
			var bz := -hd + 0.15 + zi * 0.31
			if bx > hw - 0.15 or bz > hd - 0.1:
				continue
			var vertical := (xi + zi) % 2 == 0
			inner.add_box(MeshKit.xf_at(Vector3(bx, 0.035, bz), PI * 0.5 if vertical else 0.0), Vector3(0.34 if not vertical else 0.27, 0.025, 0.27 if not vertical else 0.34), U.vary(Color(0.76, 0.46, 0.36), rng, 0.05), 0.012)
	# brick knee walls (except the doorway)
	var segs := [
		[Vector3(-hw, 0, 0), Vector3(0.22, knee, D + 0.2)], [Vector3(hw, 0, 0), Vector3(0.22, knee, D + 0.2)],
		[Vector3(0, 0, -hd), Vector3(W + 0.2, knee, 0.22)],
		[Vector3(-(hw + door_hw) * 0.5, 0, hd), Vector3(hw - door_hw + 0.1, knee, 0.22)],
		[Vector3((hw + door_hw) * 0.5, 0, hd), Vector3(hw - door_hw + 0.1, knee, 0.22)]]
	for s in segs:
		var pos: Vector3 = s[0]
		var sz: Vector3 = s[1]
		frame.add_box(MeshKit.xf_at(pos + Vector3(0, knee * 0.5, 0)), sz, brick, 0.03)
		frame.add_box(MeshKit.xf_at(pos + Vector3(0, knee + 0.03, 0)), sz + Vector3(0.06, -knee + 0.06, 0.06), Color(0.85, 0.82, 0.76), 0.02)
	# posts
	var side_z := [-hd, -hd * 0.5, 0.0, hd * 0.5, hd]
	for sx in [-1.0, 1.0]:
		for z in side_z:
			frame.add_box(MeshKit.xf_at(Vector3(sx * hw, (knee + eave) * 0.5, z)), Vector3(0.1, eave - knee, 0.1), fcol, 0.02)
		frame.add_box(MeshKit.xf_at(Vector3(sx * hw, eave, 0)), Vector3(0.14, 0.12, D + 0.2), fcol, 0.02)
		frame.add_box(MeshKit.xf_at(Vector3(sx * hw, 1.55, 0)), Vector3(0.08, 0.06, D), fcol, 0.01)
	for x in [-hw * 0.5, 0.0, hw * 0.5]:
		frame.add_box(MeshKit.xf_at(Vector3(x, (knee + eave) * 0.5, -hd)), Vector3(0.1, eave - knee, 0.1), fcol, 0.02)
	frame.add_box(MeshKit.xf_at(Vector3(0, 1.55, -hd)), Vector3(W, 0.06, 0.08), fcol, 0.01)
	for x in [-door_hw, door_hw]:
		frame.add_box(MeshKit.xf_at(Vector3(x, 1.2, hd)), Vector3(0.12, 2.4, 0.12), fcol, 0.02)
	frame.add_box(MeshKit.xf_at(Vector3(0, 2.42, hd)), Vector3(door_hw * 2.0 + 0.1, 0.12, 0.12), fcol, 0.02)
	for x in [-(hw + door_hw) * 0.5, (hw + door_hw) * 0.5]:
		frame.add_box(MeshKit.xf_at(Vector3(x, (knee + eave) * 0.5, hd)), Vector3(0.08, eave - knee, 0.08), fcol, 0.02)
	# rafters + ridge
	var run := hw + 0.12
	var rise := ridge - eave
	var slope := atan2(rise, run)
	var rlen := sqrt(run * run + rise * rise)
	var rafter_z := [-hd - 0.1, -hd * 0.5, 0.0, hd * 0.5, hd + 0.1]
	for sx in [-1.0, 1.0]:
		var rb := Basis(Vector3.BACK, -slope * sx)
		for z in rafter_z:
			frame.add_box(Transform3D(rb, Vector3(sx * run * 0.5, eave + rise * 0.5 + 0.06, z)), Vector3(rlen, 0.1, 0.08), fcol, 0.02)
		# roof glass
		var gxf := Transform3D(rb, Vector3(sx * run * 0.5, eave + rise * 0.5 + 0.06, 0))
		glass.add_box(gxf, Vector3(rlen, 0.02, D + 0.2), Color.WHITE, 0.0)
		# roof vents (one propped open on the south side)
	frame.add_box(MeshKit.xf_at(Vector3(0, ridge + 0.08, 0)), Vector3(0.16, 0.16, D + 0.4), fcol, 0.03)
	for sz in [-1.0, 1.0]:
		frame.add_lathe(MeshKit.xf_at(Vector3(0, ridge + 0.14, sz * (hd + 0.2))), [Vector2(0.06, 0), Vector2(0.09, 0.1), Vector2(0.05, 0.22), Vector2(0.0, 0.3)], 8, U.TEAL_DARK)
	# gable frames
	for sz in [-1.0, 1.0]:
		frame.add_box(MeshKit.xf_at(Vector3(0, (eave + ridge) * 0.5 + 0.05, sz * hd)), Vector3(0.08, rise, 0.08), fcol, 0.01)
	# glass panes: sides, back, front, gables
	for sx in [-1.0, 1.0]:
		glass.add_box(MeshKit.xf_at(Vector3(sx * hw, (knee + eave) * 0.5, 0)), Vector3(0.02, eave - knee, D), Color.WHITE, 0.0)
	glass.add_box(MeshKit.xf_at(Vector3(0, (knee + eave) * 0.5, -hd)), Vector3(W, eave - knee, 0.02), Color.WHITE, 0.0)
	for sx in [-1.0, 1.0]:
		glass.add_box(MeshKit.xf_at(Vector3(sx * (hw + door_hw) * 0.5, (knee + eave) * 0.5, hd)), Vector3(hw - door_hw, eave - knee, 0.02), Color.WHITE, 0.0)
	for sz in [-1.0, 1.0]:
		var z: float = sz * hd
		glass.add_tri(Transform3D(), Vector3(-hw, eave, z), Vector3(0, ridge, z), Vector3(hw, eave, z), Color.WHITE)
		glass.add_tri(Transform3D(), Vector3(-hw, eave, z), Vector3(hw, eave, z), Vector3(0, ridge, z), Color.WHITE)
	glass.add_box(MeshKit.xf_at(Vector3(0, 2.46, hd)), Vector3(door_hw * 2, 0.1, 0.02), Color.WHITE, 0.0)
	# open double doors
	for sx in [-1.0, 1.0]:
		var hinge := Vector3(sx * door_hw, 0, hd + 0.06)
		var dxf := Transform3D(Basis(Vector3.UP, -sx * deg_to_rad(105.0)), hinge)
		var leaf_w := door_hw - 0.04
		frame.add_box(dxf * MeshKit.xf_at(Vector3(-sx * leaf_w * 0.5, 1.18, 0)), Vector3(leaf_w, 0.08, 0.06), fcol, 0.01)
		frame.add_box(dxf * MeshKit.xf_at(Vector3(-sx * leaf_w * 0.5, 0.12, 0)), Vector3(leaf_w, 0.22, 0.06), fcol, 0.01)
		frame.add_box(dxf * MeshKit.xf_at(Vector3(-sx * leaf_w * 0.5, 2.3, 0)), Vector3(leaf_w, 0.08, 0.06), fcol, 0.01)
		frame.add_box(dxf * MeshKit.xf_at(Vector3(-sx * 0.03, 1.2, 0)), Vector3(0.07, 2.3, 0.06), fcol, 0.01)
		frame.add_box(dxf * MeshKit.xf_at(Vector3(-sx * (leaf_w - 0.03), 1.2, 0)), Vector3(0.07, 2.3, 0.06), fcol, 0.01)
		glass.add_box(dxf * MeshKit.xf_at(Vector3(-sx * leaf_w * 0.5, 1.25, 0)), Vector3(leaf_w - 0.06, 2.0, 0.015), Color.WHITE, 0.0)
		frame.add_blob(dxf * MeshKit.xf_at(Vector3(-sx * (leaf_w - 0.12), 1.15, 0.05)), Vector3(0.03, 0.03, 0.03), Color(0.85, 0.7, 0.3), 1, 0.0)
	# --- interior ---
	# back staging (two tiers) with pots
	var shelf_x0 := -hw + 0.3
	var shelf_x1 := 0.9
	for tier in 2:
		var y := 0.55 + tier * 0.45
		var z := -hd + 0.35 + (0.0 if tier == 1 else 0.25)
		inner.add_box(MeshKit.xf_at(Vector3((shelf_x0 + shelf_x1) * 0.5, y, z)), Vector3(shelf_x1 - shelf_x0, 0.05, 0.45 if tier == 0 else 0.3), U.WOOD_LIGHT, 0.015)
		var n := 6 if tier == 0 else 5
		for i in n:
			var px := lerpf(shelf_x0 + 0.2, shelf_x1 - 0.2, float(i) / (n - 1))
			var ph := rng.randf_range(0.18, 0.26)
			U.pot(inner, Vector3(px, y + 0.03, z), ph)
			_pot_plant(inner, Vector3(px, y + 0.03 + ph, z), rng)
	for x in [shelf_x0 + 0.05, shelf_x1 - 0.05]:
		for z in [-hd + 0.2, -hd + 0.75]:
			inner.add_box(MeshKit.xf_at(Vector3(x, 0.5, z)), Vector3(0.06, 1.0, 0.06), U.WOOD, 0.01)
	# cast-iron stove, back right corner, with its pipe through the roof
	var st := Vector3(hw - 0.6, 0, -hd + 0.6)
	inner.add_lathe(MeshKit.xf_at(st + Vector3(0, 0.18, 0)), [Vector2(0.28, 0), Vector2(0.33, 0.08), Vector2(0.33, 0.6), Vector2(0.28, 0.68), Vector2(0.12, 0.72)], 14, U.IRON, Callable(), true, true)
	for a in 3:
		var ang := TAU * a / 3.0 + 0.3
		inner.add_stick(st + Vector3(cos(ang) * 0.22, 0.2, sin(ang) * 0.22), st + Vector3(cos(ang) * 0.28, 0.0, sin(ang) * 0.28), 0.03, 0.03, U.IRON, 5)
	inner.add_lathe(MeshKit.xf_at(st + Vector3(0, 0.9, 0)), [Vector2(0.07, 0), Vector2(0.07, ridge + 0.3 - 0.9)], 8, U.IRON, Callable(), false, true)
	var gl := MeshKit.new()
	gl.add_box(MeshKit.xf_at(st + Vector3(-0.2, 0.45, 0.2), -PI * 0.25), Vector3(0.2, 0.18, 0.12), Color(1.0, 0.45, 0.12, 1.0), 0.03)
	gl.add_box(MeshKit.xf_at(Vector3(-hw + 0.18, 1.6, -0.2), PI * 0.5), Vector3(0.05, 0.4, 0.02), Color(0.95, 0.3, 0.2, 0.6), 0.0)
	# a little thermometer on the west post
	inner.add_box(MeshKit.xf_at(Vector3(-hw + 0.16, 1.6, -0.2)), Vector3(0.03, 0.5, 0.12), Color(0.92, 0.92, 0.88), 0.01)
	# potting bench on the west side with a citrus tree in a tub
	inner.add_box(MeshKit.xf_at(Vector3(-hw + 0.45, 0.72, 0.9)), Vector3(0.55, 0.06, 1.3), U.WOOD_LIGHT, 0.02)
	for z in [0.35, 1.45]:
		inner.add_box(MeshKit.xf_at(Vector3(-hw + 0.45, 0.36, z)), Vector3(0.5, 0.72, 0.06), U.WOOD, 0.01)
	U.watering_can(inner, MeshKit.xf_at(Vector3(-hw + 0.45, 0.75, 0.55), 0.6), U.TEAL)
	U.pot(inner, Vector3(-hw + 0.45, 0.75, 1.2), 0.22, Color(0.86, 0.55, 0.38))
	_pot_plant(inner, Vector3(-hw + 0.45, 0.97, 1.2), rng)
	var tub := Vector3(-hw + 0.5, 0, -0.5)
	inner.add_lathe(MeshKit.xf_at(tub), [Vector2(0.28, 0), Vector2(0.33, 0.42)], 12, U.WOOD, Callable(), true, false)
	inner.add_cylinder(MeshKit.xf_at(tub + Vector3(0, 0.38, 0)), 0.3, 0.3, 0.01, 12, U.SOIL)
	inner.add_stick(tub + Vector3(0, 0.38, 0), tub + Vector3(0.05, 1.3, 0), 0.05, 0.03, U.WOOD_DARK, 6)
	var tree_k := MeshKit.new()
	for i in 5:
		var o := Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(1.35, 1.8), rng.randf_range(-0.3, 0.3))
		tree_k.add_blob(MeshKit.xf_at(tub + o), Vector3(0.3, 0.26, 0.3), U.vary(Color(0.3, 0.55, 0.25), rng), 1, 0.3, i, 0.4)
	for i in 8:
		var o := Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(1.3, 1.9), rng.randf_range(-0.4, 0.4))
		tree_k.add_blob(MeshKit.xf_at(tub + o), Vector3(0.05, 0.05, 0.05), Color(1.0, 0.68, 0.15), 1, 0.0, i, 0.4)
	# hanging baskets
	for hp: Vector3 in [Vector3(-1.3, 0, 0.6), Vector3(1.4, 0, 1.0)]:
		inner.add_stick(hp + Vector3(0, ridge - 0.5, 0), hp + Vector3(0, 2.05, 0), 0.01, 0.01, U.WOOD_DARK, 3)
		inner.add_lathe(MeshKit.xf_at(hp + Vector3(0, 1.85, 0)), [Vector2(0.05, 0), Vector2(0.2, 0.12), Vector2(0.22, 0.2)], 10, U.STRAW_DARK, Callable(), true, false)
		for i in 6:
			var a := TAU * i / 6.0
			tree_k.add_blob(MeshKit.xf_at(hp + Vector3(cos(a) * 0.2, 1.95 - rng.randf() * 0.25, sin(a) * 0.2)), Vector3(0.12, 0.16, 0.12), U.vary(Color(0.35, 0.6, 0.3), rng), 1, 0.3, i, 0.6)
		_flowers_on(inner, hp + Vector3(0, 2.0, 0), 0.15, rng, Color(0.98, 0.55, 0.7), 0.3)
	# east side: big leafy plant in a pot
	U.pot(inner, Vector3(hw - 0.45, 0, 0.9), 0.45, U.TERRACOTTA)
	for i in 7:
		var a := TAU * i / 7.0
		var tip := Vector3(hw - 0.45 + cos(a) * 0.55, 1.05 + rng.randf() * 0.4, 0.9 + sin(a) * 0.55)
		tree_k.add_stick(Vector3(hw - 0.45, 0.4, 0.9), tip, 0.025, 0.015, U.LEAF_DARK, 4)
		tree_k.add_blob(Transform3D(MeshKit.basis_from_y(tip - Vector3(hw - 0.45, 0.4, 0.9)), tip), Vector3(0.22, 0.05, 0.14), U.vary(Color(0.28, 0.5, 0.22), rng), 1, 0.2, i, 0.8)
	var frame_mi := U.mesh_node(root, frame, Materials.world(), "Frame")
	var inner_mi := U.mesh_node(root, inner, Materials.world(), "Interior")
	U.mesh_node(root, tree_k, Materials.foliage(), "Plants")
	U.mesh_node(root, gl, Materials.emissive(), "Glow")
	var glass_mi := U.mesh_node(root, glass, Materials.glass(), "Glass", false)
	if fader:
		fader.register(frame_mi, L.GREENHOUSE + Vector3(0, 1.8, 0), 3.4, 0.6)
	# sun shafts through the glass
	var sun_dir := (Basis.from_euler(Vector3(deg_to_rad(-42.0), deg_to_rad(-38.0), 0.0)) * Vector3.FORWARD).normalized()
	var beams := MeshKit.new()
	beams.jitter = 0.0
	for bp: Vector3 in [Vector3(-1.0, 0.1, -0.6), Vector3(0.4, 0.1, 0.2), Vector3(1.3, 0.1, -1.0), Vector3(-0.3, 0.1, 1.2)]:
		var top: Vector3 = bp - sun_dir * 3.4
		var axis := (bp - top).normalized()
		var side := axis.cross(Vector3.UP).normalized()
		var side2 := axis.cross(side).normalized()
		for s: Vector3 in [side, side2]:
			var w: float = rng.randf_range(0.35, 0.6)
			var a2: Vector3 = top - s * w
			var b2: Vector3 = top + s * w
			var c2: Vector3 = bp + s * w
			var d2: Vector3 = bp - s * w
			var base := beams.verts.size()
			beams._add_vertex(a2, s.cross(axis), Color.WHITE, Vector2(0, 0))
			beams._add_vertex(b2, s.cross(axis), Color.WHITE, Vector2(1, 0))
			beams._add_vertex(c2, s.cross(axis), Color.WHITE, Vector2(1, 1))
			beams._add_vertex(d2, s.cross(axis), Color.WHITE, Vector2(0, 1))
			beams.indices.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	U.mesh_node(root, beams, Materials.sunbeam(), "SunShafts", false).add_to_group("high_only")
	# warm lights
	var warm := OmniLight3D.new()
	warm.position = Vector3(0, 2.2, -0.2)
	warm.light_color = Color(1.0, 0.78, 0.5)
	warm.light_energy = 1.1
	warm.omni_range = 4.6
	warm.shadow_enabled = false
	root.add_child(warm)
	var stove_light := OmniLight3D.new()
	stove_light.name = "StoveLight"
	stove_light.position = st + Vector3(-0.35, 0.5, 0.35)
	stove_light.light_color = Color(1.0, 0.5, 0.2)
	stove_light.light_energy = 1.4
	stove_light.omni_range = 2.4
	root.add_child(stove_light)
	root.set_meta("stove_light", stove_light)
	# dust motes drifting in the warm air
	root.add_child(_dust_motes(Vector3(0, 1.4, 0), Vector3(2.2, 1.1, 1.8)))
	# colliders
	var body := U.static_body(root)
	for sx in [-1.0, 1.0]:
		U.box_collider(body, MeshKit.xf_at(Vector3(sx * hw, 1.3, 0)), Vector3(0.24, 2.6, D + 0.2))
		U.box_collider(body, MeshKit.xf_at(Vector3(sx * (hw + door_hw) * 0.5, 1.3, hd)), Vector3(hw - door_hw + 0.1, 2.6, 0.24))
		var hinge := Vector3(sx * door_hw, 0, hd + 0.06)
		var dxf := Transform3D(Basis(Vector3.UP, -sx * deg_to_rad(105.0)), hinge)
		U.box_collider(body, dxf * MeshKit.xf_at(Vector3(-sx * (door_hw - 0.04) * 0.5, 1.2, 0)), Vector3(door_hw - 0.04, 2.4, 0.08))
	U.box_collider(body, MeshKit.xf_at(Vector3(0, 1.3, -hd)), Vector3(W + 0.2, 2.6, 0.24))
	U.box_collider(body, MeshKit.xf_at(Vector3((shelf_x0 + shelf_x1) * 0.5, 0.6, -hd + 0.5)), Vector3(shelf_x1 - shelf_x0, 1.2, 0.7))
	U.cylinder_collider(body, st, 0.38, 1.0)
	U.box_collider(body, MeshKit.xf_at(Vector3(-hw + 0.45, 0.4, 0.9)), Vector3(0.6, 0.8, 1.4))
	U.cylinder_collider(body, tub, 0.36, 0.5)
	U.cylinder_collider(body, Vector3(hw - 0.45, 0, 0.9), 0.32, 0.5)
	return root


static func _pot_plant(k: MeshKit, top: Vector3, rng: RandomNumberGenerator) -> void:
	var kind := rng.randi() % 3
	match kind:
		0:
			for i in 3:
				k.add_blob(MeshKit.xf_at(top + Vector3(rng.randf_range(-0.06, 0.06), 0.06 + i * 0.03, rng.randf_range(-0.06, 0.06))), Vector3(0.09, 0.07, 0.09), U.vary(U.LEAF, rng), 1, 0.3, i)
		1:
			for i in 5:
				var a := TAU * i / 5.0
				k.add_stick(top, top + Vector3(cos(a) * 0.1, 0.22, sin(a) * 0.1), 0.02, 0.008, U.vary(Color(0.45, 0.66, 0.3), rng), 4)
		2:
			k.add_blob(MeshKit.xf_at(top + Vector3(0, 0.08, 0)), Vector3(0.1, 0.09, 0.1), U.vary(U.LEAF_DARK, rng), 1, 0.25, 3)
			for i in 3:
				k.add_blob(MeshKit.xf_at(top + Vector3(rng.randf_range(-0.07, 0.07), 0.15, rng.randf_range(-0.07, 0.07))), Vector3(0.035, 0.03, 0.035), [Color(0.95, 0.45, 0.55), Color(1.0, 0.85, 0.4), Color(0.9, 0.95, 1.0)][rng.randi() % 3], 1, 0.0)


static func _dust_motes(center: Vector3, extents: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "DustMotes"
	p.add_to_group("high_only")
	p.position = center
	p.amount = 60
	p.lifetime = 8.0
	p.preprocess = 8.0
	p.visibility_aabb = AABB(-extents * 1.5, extents * 3.0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.gravity = Vector3(0, 0.02, 0)
	pm.initial_velocity_min = 0.02
	pm.initial_velocity_max = 0.08
	pm.direction = Vector3(0.3, 1, 0)
	pm.spread = 180.0
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.4
	pm.turbulence_noise_scale = 2.0
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 0.9, 0.7, 0.0))
	ramp.add_point(0.2, Color(1, 0.9, 0.7, 0.9))
	ramp.add_point(0.8, Color(1, 0.9, 0.7, 0.9))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 0.9, 0.7, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = ramp
	pm.color_ramp = gt
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.025, 0.025)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.0, 0.92, 0.7)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.85, 0.55)
	mat.emission_energy_multiplier = 1.5
	quad.material = mat
	p.draw_pass_1 = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


# ------------------------------------------------------------------- well
static func well(fader: OcclusionFader) -> Node3D:
	var root := Node3D.new()
	root.name = "Well"
	root.position = L.WELL
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	var k := MeshKit.new()
	var R := 0.78
	# stone courses
	for course in 4:
		var n := 11
		var y := 0.12 + course * 0.2
		for i in n:
			var a := TAU * (float(i) + (0.5 if course % 2 == 1 else 0.0)) / n
			var p := Vector3(cos(a) * R, y, sin(a) * R)
			k.add_box(MeshKit.xf_at(p, -a + PI * 0.5 + rng.randf_range(-0.05, 0.05)), Vector3(0.46, 0.19, 0.26), U.vary(U.STONE, rng, 0.08), 0.06)
	k.add_torus(MeshKit.xf_at(Vector3(0, 0.86, 0)), R, 0.15, U.STONE_DARK.lightened(0.1), 22, 6)
	k.add_lathe(MeshKit.xf_at(Vector3(0, -0.2, 0)), [Vector2(R - 0.1, 1.0), Vector2(R - 0.1, 0.0)], 18, Color(0.18, 0.16, 0.15), Callable(), false, false)
	k.add_cylinder(MeshKit.xf_at(Vector3(0, 0.35, 0)), R - 0.1, R - 0.1, 0.01, 18, Color(0.08, 0.16, 0.2))
	# posts, axle, crank, roof
	for sx in [-1.0, 1.0]:
		k.add_box(MeshKit.xf_at(Vector3(sx * (R + 0.05), 1.15, 0)), Vector3(0.14, 2.3, 0.14), U.WOOD, 0.03)
	var axle_y := 1.75
	k.add_lathe(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(R + 0.2, axle_y, 0)), [Vector2(0.06, 0), Vector2(0.06, 2 * R + 0.4)], 10, U.WOOD_LIGHT, Callable(), true, true)
	k.add_lathe(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.28, axle_y, 0)), [Vector2(0.11, 0), Vector2(0.11, 0.56)], 12, Color(0.78, 0.68, 0.48), Callable(), true, true)
	k.add_box(MeshKit.xf_at(Vector3(R + 0.25, axle_y - 0.13, 0)), Vector3(0.05, 0.3, 0.06), U.IRON, 0.01)
	k.add_lathe(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(R + 0.42, axle_y - 0.26, 0)), [Vector2(0.03, 0), Vector2(0.03, 0.18)], 6, U.WOOD_DARK, Callable(), true, true)
	var ridge := 2.65
	for sz in [-1.0, 1.0]:
		var rxf := Transform3D(Basis(Vector3.RIGHT, sz * 0.62), Vector3(0, ridge - 0.28, sz * 0.4))
		k.add_box(rxf, Vector3(2 * R + 0.6, 0.06, 1.0), U.WOOD_DARK, 0.02)
		for r in 4:
			for t in 7:
				var xx := -R - 0.25 + (t + 0.5 + (0.5 if r % 2 else 0.0)) * (2 * R + 0.5) / 7.0
				if xx > R + 0.28:
					continue
				k.add_box(rxf * Transform3D(Basis(Vector3.RIGHT, 0.1), Vector3(xx, 0.06, -0.4 + r * 0.27)), Vector3(0.25, 0.04, 0.3), U.vary(Color(0.55, 0.38, 0.28), rng, 0.05), 0.015)
	k.add_box(MeshKit.xf_at(Vector3(0, ridge, 0)), Vector3(2 * R + 0.7, 0.1, 0.12), U.WOOD_DARK, 0.02)
	# a bucket and a watering can resting beside the well
	U.bucket(k, MeshKit.xf_at(Vector3(1.05, 0, 0.55)), 0.3, true)
	U.watering_can(k, MeshKit.xf_at(Vector3(-0.95, 0, 0.7), 2.2), Color(0.85, 0.55, 0.32))
	var mi := U.mesh_node(root, k, Materials.world(), "Well")
	if fader:
		fader.register(mi, L.WELL + Vector3(0, 1.8, 0), 1.6)
	# hanging bucket on its rope (swings gently, see AmbientLife)
	var swing := Node3D.new()
	swing.name = "BucketSwing"
	swing.position = Vector3(0.28, axle_y, 0)
	var bk := MeshKit.new()
	bk.add_stick(Vector3(0, 0, 0), Vector3(0, -0.55, 0), 0.012, 0.012, Color(0.8, 0.7, 0.5), 4)
	U.bucket(bk, MeshKit.xf_at(Vector3(0, -0.85, 0)), 0.28)
	U.mesh_node(swing, bk, Materials.world(), "Bucket")
	root.add_child(swing)
	root.set_meta("swing", swing)
	# small water surface deep inside
	var water := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = R - 0.1
	disc.bottom_radius = R - 0.1
	disc.height = 0.01
	water.mesh = disc
	var wm := Materials.water()
	wm.set_shader_parameter("deep_color", Color(0.05, 0.15, 0.2))
	wm.set_shader_parameter("shallow_color", Color(0.3, 0.5, 0.55))
	water.material_override = wm
	water.position = Vector3(0, 0.37, 0)
	root.add_child(water)
	var body := U.static_body(root)
	U.cylinder_collider(body, Vector3.ZERO, R + 0.2, 1.0)
	for sx in [-1.0, 1.0]:
		U.box_collider(body, MeshKit.xf_at(Vector3(sx * (R + 0.05), 1.15, 0)), Vector3(0.16, 2.3, 0.16))
	U.cylinder_collider(body, Vector3(1.05, 0, 0.55), 0.18, 0.3)
	return root
