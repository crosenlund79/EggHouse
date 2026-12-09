class_name Vegetation
extends RefCounted
## Trees, bushes, grass tufts, wildflowers, rocks and mushrooms.

const L := preload("res://src/world/layout.gd")
const U := preload("res://src/world/build_util.gd")

const TREES := [
	["apple", Vector2(-4.4, -9.4), 1.0],
	["oak", Vector2(13.4, -9.6), 1.25],
	["oak", Vector2(-14.0, -8.6), 1.1],
	["birch", Vector2(-15.2, -0.6), 0.95],
	["birch", Vector2(-14.6, -3.6), 0.8],
	["birch", Vector2(15.5, -2.2), 0.9],
	["pine", Vector2(-12.0, 10.6), 1.0],
	["pine", Vector2(-15.0, 8.6), 0.8],
	["oak", Vector2(11.4, 10.6), 0.95],
	["pine", Vector2(14.6, 7.4), 0.9],
	["birch", Vector2(7.2, 11.4), 0.85],
	["birch", Vector2(3.0, -11.2), 0.9],
	["pine", Vector2(-1.4, -11.6), 1.05],
	["apple", Vector2(-6.8, 11.0), 0.85],
	["round", Vector2(9.0, 8.6), 0.8],
	["round", Vector2(5.6, -11.3), 0.75],
	["pine", Vector2(-8.6, -11.2), 0.85],
	["round", Vector2(15.6, 3.8), 0.6],
]


static func build(parent: Node3D, fader: OcclusionFader) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var trees := Node3D.new()
	trees.name = "Trees"
	parent.add_child(trees)
	var body := U.static_body(trees, "TreeBodies")
	for t in TREES:
		var kind: String = t[0]
		var p2: Vector2 = t[1]
		var s: float = t[2]
		var pos := Vector3(p2.x, L.height_at(p2.x, p2.y) - 0.05, p2.y)
		_tree(trees, kind, pos, s, rng, fader)
		U.cylinder_collider(body, pos, 0.22 * s + 0.05, 2.0)
	_bushes(parent, rng, fader)
	_rocks(parent, rng)
	_grass(parent, rng)
	_flowers(parent, rng)


static func _tree(parent: Node3D, kind: String, pos: Vector3, s: float, rng: RandomNumberGenerator, fader: OcclusionFader) -> void:
	var trunk := MeshKit.new()
	var leaves := MeshKit.new()
	var node := Node3D.new()
	node.name = kind.capitalize()
	parent.add_child(node)
	var lean := Vector3(rng.randf_range(-0.15, 0.15), 1.0, rng.randf_range(-0.15, 0.15)).normalized()
	var canopy_center := Vector3.ZERO
	var canopy_r := 1.5
	match kind:
		"oak", "apple", "round":
			var h := (2.2 if kind == "oak" else 1.7) * s
			if kind == "round":
				h = 1.2 * s
			var top := pos + lean * h
			var bark := Color(0.47, 0.35, 0.26) if kind != "apple" else Color(0.5, 0.38, 0.3)
			trunk.add_lathe(Transform3D(MeshKit.basis_from_y(lean), pos), [Vector2(0.42 * s, -0.1), Vector2(0.3 * s, 0.05), Vector2(0.22 * s, 0.3 * s), Vector2(0.17 * s, h * 0.7), Vector2(0.12 * s, h)], 9, bark)
			# root flares
			for r in 4:
				var a := TAU * r / 4.0 + rng.randf() * 0.6
				trunk.add_stick(pos + Vector3(0, 0.15 * s, 0), pos + Vector3(cos(a) * 0.55 * s, -0.05, sin(a) * 0.55 * s), 0.1 * s, 0.03 * s, bark, 5)
			# branches
			var tips: Array[Vector3] = []
			for b in 4:
				var a := TAU * b / 4.0 + rng.randf_range(-0.4, 0.4)
				var start := pos + lean * h * rng.randf_range(0.55, 0.85)
				var tip := start + Vector3(cos(a) * 0.9 * s, rng.randf_range(0.5, 0.9) * s, sin(a) * 0.9 * s)
				trunk.add_stick(start, tip, 0.09 * s, 0.04 * s, bark, 6)
				tips.append(tip)
			tips.append(top + Vector3(0, 0.4 * s, 0))
			var greens := [Color(0.36, 0.58, 0.24), Color(0.44, 0.64, 0.26), Color(0.30, 0.52, 0.22)]
			if kind == "round":
				greens = [Color(0.42, 0.62, 0.30), Color(0.50, 0.68, 0.32)]
			canopy_center = top + Vector3(0, 0.6 * s, 0)
			canopy_r = 1.9 * s
			leaves.add_blob(MeshKit.xf_at(canopy_center, rng.randf() * TAU), Vector3(1.35, 1.05, 1.35) * s, greens[0], 2, 0.22, rng.randi() % 999, 0.6)
			for tp in tips:
				var r := rng.randf_range(0.75, 1.0) * s
				leaves.add_blob(MeshKit.xf_at(tp + Vector3(0, 0.15 * s, 0), rng.randf() * TAU), Vector3(r, r * 0.82, r), U.vary(greens[rng.randi() % greens.size()], rng, 0.04), 2, 0.25, rng.randi() % 999, 0.8, 0.0, func(n: Vector3, w: Vector3) -> Color:
					var lit := clampf(n.y * 0.5 + 0.5, 0.0, 1.0)
					var g: Color = greens[0]
					return g.darkened(0.25).lerp(g.lightened(0.18), lit))
			if kind == "apple":
				for i in 14:
					var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 0.6), rng.randf_range(-1, 1)).normalized()
					leaves.add_blob(MeshKit.xf_at(canopy_center + d * 1.25 * s), Vector3(0.08, 0.08, 0.08), Color(0.88, 0.2, 0.18) if i % 4 else Color(0.95, 0.75, 0.2), 1, 0.0, i, 0.6)
				# a few fallen apples
				for i in 3:
					var gp := pos + Vector3(rng.randf_range(-1.2, 1.2), 0, rng.randf_range(-1.2, 1.2))
					trunk.add_blob(MeshKit.xf_at(Vector3(gp.x, L.height_at(gp.x, gp.z) + 0.05, gp.z)), Vector3(0.08, 0.075, 0.08), Color(0.85, 0.22, 0.2), 1, 0.0, i)
		"birch":
			var h := 2.6 * s
			var bark_fn := func(t: float, y: float, a: float) -> Color:
				var band := sin(y * 23.0 + a * 2.0) * sin(y * 7.0 - a)
				return Color(0.25, 0.23, 0.22) if band > 0.72 else Color(0.93, 0.91, 0.86)
			trunk.add_lathe(Transform3D(MeshKit.basis_from_y(lean), pos), [Vector2(0.17 * s, -0.1), Vector2(0.13 * s, 0.2), Vector2(0.1 * s, h * 0.6), Vector2(0.06 * s, h)], 8, Color.WHITE, bark_fn)
			var top := pos + lean * h
			canopy_center = top + Vector3(0, 0.2, 0)
			canopy_r = 1.3 * s
			for i in 6:
				var o := Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.9, 0.5), rng.randf_range(-0.6, 0.6)) * s
				var r := rng.randf_range(0.5, 0.75) * s
				leaves.add_blob(MeshKit.xf_at(top + o, rng.randf() * TAU), Vector3(r, r * 1.1, r), U.vary(Color(0.56, 0.72, 0.30), rng, 0.05), 2, 0.3, rng.randi() % 999, 0.9)
			for b in 3:
				var a := rng.randf() * TAU
				var start := pos + lean * h * rng.randf_range(0.5, 0.75)
				trunk.add_stick(start, start + Vector3(cos(a) * 0.5, 0.45, sin(a) * 0.5) * s, 0.045 * s, 0.02 * s, Color(0.9, 0.88, 0.84), 5)
		"pine":
			var h := 3.4 * s
			trunk.add_lathe(MeshKit.xf_at(pos), [Vector2(0.22 * s, -0.1), Vector2(0.15 * s, 0.3), Vector2(0.08 * s, h * 0.8)], 8, Color(0.45, 0.32, 0.24))
			var layers := 5
			canopy_center = pos + Vector3(0, h * 0.6, 0)
			canopy_r = 1.6 * s
			for i in layers:
				var t := float(i) / layers
				var y0 := lerpf(0.6, h * 0.95, t)
				var r := lerpf(1.35, 0.4, t) * s
				var lh := lerpf(1.0, 0.75, t) * s
				var col := U.vary(Color(0.20, 0.45, 0.32).lerp(Color(0.30, 0.56, 0.36), t), rng, 0.03)
				var wav := rng.randf() * TAU
				leaves.add_lathe(MeshKit.xf_at(pos + Vector3(0, y0, 0), rng.randf() * TAU), [Vector2(r * 0.6, 0), Vector2(r, 0.08), Vector2(r * 0.94, 0.16), Vector2(r * 0.45, lh * 0.65), Vector2(0.02, lh)], 14, col, func(tt: float, yy: float, a: float) -> Color:
					var c2 := col.lightened(0.15 * tt)
					c2.a = 0.3 + tt * 0.5
					return c2, true, false)
	var tmi := U.mesh_node(node, trunk, Materials.world(), "Trunk")
	var lmi := U.mesh_node(node, leaves, Materials.foliage(), "Canopy")
	if fader:
		fader.register(lmi, canopy_center, canopy_r * 1.05)
		fader.register(tmi, pos + Vector3(0, 1.0, 0), 0.7)


static func _bushes(parent: Node3D, rng: RandomNumberGenerator, fader: OcclusionFader) -> void:
	var k := MeshKit.new()
	var spots := [
		Vector2(-11.6, -3.6), Vector2(-5.6, -3.8), Vector2(-5.7, -8.6), Vector2(-12.2, -8.9),
		Vector2(5.0, -3.8), Vector2(11.6, -3.9), Vector2(11.8, -8.9),
		Vector2(-1.6, 6.2), Vector2(2.6, 8.8), Vector2(-3.6, 8.6), Vector2(8.2, 6.4),
		Vector2(14.2, 5.6), Vector2(-15.0, 3.2), Vector2(4.0, -8.0), Vector2(-2.4, -6.0),
		Vector2(1.2, -5.8), Vector2(-0.4, -8.6), Vector2(-14.6, 5.4), Vector2(12.8, -0.6), Vector2(6.2, 9.8),
	]
	var flower_cols := [Color(0.62, 0.72, 0.95), Color(0.95, 0.65, 0.78), Color(0.98, 0.96, 0.92), Color(0.98, 0.85, 0.45)]
	for i in spots.size():
		var sp: Vector2 = spots[i]
		if not L.is_free(sp.x, sp.y, 0.3) and i > 6:
			continue
		var y := L.height_at(sp.x, sp.y)
		var s := rng.randf_range(0.5, 0.8)
		var green := U.vary(Color(0.34, 0.56, 0.26), rng, 0.05)
		for b in 3:
			var o := Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35)) * s
			var r := s * rng.randf_range(0.45, 0.65)
			k.add_blob(MeshKit.xf_at(Vector3(sp.x, y + r * 0.6, sp.y) + o, rng.randf() * TAU), Vector3(r, r * 0.85, r), green, 2, 0.25, rng.randi() % 999, 0.5, 0.3)
		if i % 2 == 0:
			var fc: Color = flower_cols[i % flower_cols.size()]
			for f in 9:
				var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.1, 1.0), rng.randf_range(-1, 1)).normalized()
				k.add_blob(MeshKit.xf_at(Vector3(sp.x, y + s * 0.5, sp.y) + d * s * 0.62), Vector3(0.11, 0.09, 0.11), U.vary(fc, rng, 0.05), 1, 0.3, f, 0.5)
	U.mesh_node(parent, k, Materials.foliage(), "Bushes")


static func _rocks(parent: Node3D, rng: RandomNumberGenerator) -> void:
	var k := MeshKit.new()
	var placed := 0
	var tries := 0
	while placed < 16 and tries < 400:
		tries += 1
		var x := rng.randf_range(-16, 16)
		var z := rng.randf_range(-13, 13)
		if not L.is_free(x, z, 0.5):
			continue
		var s := rng.randf_range(0.2, 0.55)
		k.add_blob(MeshKit.xf_at(Vector3(x, L.height_at(x, z) + s * 0.25, z), rng.randf() * TAU), Vector3(s, s * 0.7, s * 0.85), Color(0.66, 0.64, 0.6), 1, 0.3, placed, 0.0, 0.3, func(n: Vector3, w: Vector3) -> Color:
			return Color(0.45, 0.6, 0.3) if n.y > 0.55 else Color(0.66, 0.64, 0.6))
		placed += 1
		# mushrooms beside some rocks
		if placed % 3 == 0:
			for m in 3:
				var mp := Vector3(x + rng.randf_range(-0.6, 0.6), 0, z + rng.randf_range(-0.6, 0.6))
				mp.y = L.height_at(mp.x, mp.z)
				var mh := rng.randf_range(0.08, 0.16)
				k.add_cylinder(MeshKit.xf_at(mp), 0.025, 0.02, mh, 6, Color(0.96, 0.93, 0.85))
				k.add_lathe(MeshKit.xf_at(mp + Vector3(0, mh, 0)), [Vector2(0.08, 0), Vector2(0.07, 0.04), Vector2(0.0, 0.07)], 10, Color(0.85, 0.22, 0.18), Callable(), true, false)
	U.mesh_node(parent, k, Materials.world(), "Rocks")


static func _blade_cluster() -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var normals := PackedVector3Array()
	var idx := PackedInt32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for b in 6:
		var a := rng.randf() * TAU
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x)
		var root := dir * rng.randf_range(0.0, 0.07)
		var h := rng.randf_range(0.16, 0.3)
		var bend := rng.randf_range(0.04, 0.12)
		var w := rng.randf_range(0.025, 0.04)
		var segs := 3
		var base := verts.size()
		for s in segs + 1:
			var t := float(s) / segs
			var c := root + Vector3(0, t * h, 0) + dir * bend * t * t
			var ww := w * (1.0 - t * 0.95)
			verts.push_back(c - side * ww)
			verts.push_back(c + side * ww)
			uvs.push_back(Vector2(0, t))
			uvs.push_back(Vector2(1, t))
			normals.push_back((dir + Vector3.UP).normalized())
			normals.push_back((dir + Vector3.UP).normalized())
		for s in segs:
			var i := base + s * 2
			idx.append_array([i, i + 2, i + 1, i + 1, i + 2, i + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


static func _grass(parent: Node3D, rng: RandomNumberGenerator) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 77
	noise.frequency = 0.18
	var xforms: Array[Transform3D] = []
	var tints: Array[Color] = []
	var target := 7000
	var tries := 0
	while xforms.size() < target and tries < target * 4:
		tries += 1
		var x := rng.randf_range(-L.ISLAND_A, L.ISLAND_A)
		var z := rng.randf_range(-L.ISLAND_B, L.ISLAND_B)
		var m := L.inside_margin(x, z)
		if m < 0.15:
			continue
		var pd := L.path_distance(x, z)
		if pd < -0.05:
			continue
		var dens := noise.get_noise_2d(x, z) * 0.5 + 0.5
		dens = dens * 0.8 + 0.2
		if pd < 0.6:
			dens = maxf(dens, 0.9)  # grassy path verges
		if rng.randf() > dens:
			continue
		if _blocked(x, z):
			continue
		var s := rng.randf_range(0.7, 1.3) * (1.25 if pd < 0.5 else 1.0)
		if m < 0.8:
			s *= 1.3
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.2), s)), Vector3(x, L.height_at(x, z) - 0.01, z))
		xforms.append(xf)
		var tn := noise.get_noise_2d(x * 2.3 + 9.0, z * 2.3) * 0.5 + 0.5
		tints.append(Color(lerpf(0.42, 0.56, tn), lerpf(0.5, 0.52, tn), lerpf(0.5, 0.4, tn), 1.0))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _blade_cluster()
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_custom_data(i, tints[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Grass"
	mmi.multimesh = mm
	mmi.material_override = Materials.grass()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


## Grass and flowers stay out of buildings, the nest, ice bath and beds.
static func _blocked(x: float, z: float) -> bool:
	var rects := [
		Rect2(L.COTTAGE.x - 3.0, L.COTTAGE.z - 2.4, 6.0, 4.8),
		Rect2(L.GREENHOUSE.x - 2.8, L.GREENHOUSE.z - 2.3, 5.6, 4.6),
		Rect2(8.1, 1.3, 6.0, 3.4),
		Rect2(-13.2, 2.2, 6.6, 5.6),
	]
	for r: Rect2 in rects:
		if r.has_point(Vector2(x, z)):
			return true
	if Vector2(x - L.NEST.x, z - L.NEST.z).length() < L.NEST_RADIUS + 0.25:
		return true
	if Vector2(x - L.WELL.x, z - L.WELL.z).length() < 1.0:
		return true
	for rs in L.RESERVED:
		if Vector2(x - rs[0], z - rs[1]).length() < rs[2] * 0.8:
			return true
	return false


static func _flower_mesh(kind: int) -> ArrayMesh:
	var k := MeshKit.new()
	k.jitter = 0.03
	var stem := Color(0.35, 0.55, 0.25, 0.0)
	match kind:
		0:  # daisy
			k.add_stick(Vector3.ZERO, Vector3(0, 0.22, 0), 0.008, 0.006, stem, 3)
			for i in 7:
				var a := TAU * i / 7.0
				k.add_blob(MeshKit.xf_at(Vector3(cos(a) * 0.035, 0.22, sin(a) * 0.035), -a), Vector3(0.03, 0.006, 0.012), Color(0.98, 0.97, 0.94, 1.0), 0, 0.0)
			k.add_blob(MeshKit.xf_at(Vector3(0, 0.225, 0)), Vector3(0.018, 0.01, 0.018), Color(0.98, 0.78, 0.2, 1.0), 0, 0.0)
		1:  # poppy
			k.add_stick(Vector3.ZERO, Vector3(0.02, 0.28, 0), 0.008, 0.006, stem, 3)
			k.add_lathe(MeshKit.xf_at(Vector3(0.02, 0.27, 0)), [Vector2(0.01, 0), Vector2(0.045, 0.03), Vector2(0.05, 0.05)], 7, Color(0.92, 0.25, 0.2, 1.0))
		2:  # lavender
			k.add_stick(Vector3.ZERO, Vector3(0, 0.3, 0), 0.007, 0.005, stem, 3)
			for i in 6:
				k.add_blob(MeshKit.xf_at(Vector3(0, 0.2 + i * 0.022, 0)), Vector3(0.017, 0.017, 0.017), Color(0.62, 0.48, 0.86, 1.0), 0, 0.0)
		3:  # buttercup
			k.add_stick(Vector3.ZERO, Vector3(0, 0.18, 0), 0.007, 0.005, stem, 3)
			k.add_lathe(MeshKit.xf_at(Vector3(0, 0.175, 0)), [Vector2(0.008, 0), Vector2(0.03, 0.02), Vector2(0.033, 0.03)], 6, Color(1.0, 0.86, 0.25, 1.0))
		4:  # bluebell
			k.add_stick(Vector3.ZERO, Vector3(0.03, 0.22, 0), 0.007, 0.005, stem, 3)
			for i in 3:
				k.add_lathe(Transform3D(Basis(Vector3.FORWARD, 2.6), Vector3(0.03 + i * 0.01, 0.2 - i * 0.04, 0)), [Vector2(0.004, 0), Vector2(0.018, 0.02), Vector2(0.02, 0.035)], 6, Color(0.5, 0.6, 0.95, 1.0))
	return k.commit()


static func _flowers(parent: Node3D, rng: RandomNumberGenerator) -> void:
	var clusters := []
	var tries := 0
	while clusters.size() < 70 and tries < 2000:
		tries += 1
		var x := rng.randf_range(-16, 16)
		var z := rng.randf_range(-13, 13)
		if L.inside_margin(x, z) < 0.4 or _blocked(x, z):
			continue
		var pd := L.path_distance(x, z)
		if pd < 0.15:
			continue
		if pd > 2.5 and rng.randf() < 0.5:
			continue
		clusters.append(Vector3(x, rng.randi() % 5, z))
	var per_kind := [[], [], [], [], []]
	for c: Vector3 in clusters:
		var kind := int(c.y)
		var n := rng.randi_range(5, 12)
		for i in n:
			var x := c.x + rng.randf_range(-0.6, 0.6)
			var z := c.z + rng.randf_range(-0.6, 0.6)
			if L.path_distance(x, z) < 0.05 or _blocked(x, z) or L.inside_margin(x, z) < 0.2:
				continue
			var s := rng.randf_range(0.8, 1.4)
			per_kind[kind].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(x, L.height_at(x, z) - 0.01, z)))
	for kind in 5:
		var list: Array = per_kind[kind]
		if list.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _flower_mesh(kind)
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Flowers%d" % kind
		mmi.multimesh = mm
		mmi.material_override = Materials.foliage()
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mmi)
