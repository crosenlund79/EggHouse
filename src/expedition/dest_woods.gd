class_name DestWoods
extends RefCounted
## Whispering Woods: dense, mossy woodland with winding paths, a footbridge
## over a pond, a babbling stream pool, two hidden clearings (a fairy ring
## and an old stone circle), ferns, logs, unusual mushrooms and fireflies.


static func layout(w: DestinationWorld) -> void:
	var t := w.terrain
	w.landing = Vector3(0.5, 0, 9.0)
	t.paths = [
		{"pts": [Vector2(0.5, 9.0), Vector2(-1.8, 5.2), Vector2(1.2, 1.4), Vector2(-0.8, -3.0), Vector2(-4.2, -5.8), Vector2(-8.6, -7.4)], "w": 1.7},
		{"pts": [Vector2(1.2, 1.4), Vector2(4.8, -0.6), Vector2(8.4, -3.6), Vector2(10.8, -7.0)], "w": 1.5},
		{"pts": [Vector2(-1.8, 5.2), Vector2(-6.4, 4.4), Vector2(-10.8, 1.2)], "w": 1.4},
	]
	t.ponds = [Vector4(0.2, -0.8, 0.55, 1.5), Vector4(8.6, 4.2, 0.5, 2.1)]
	t.hills = [Vector4(-12.5, -6.0, 0.9, 4.5), Vector4(12.0, 8.5, 0.7, 4.0), Vector4(-11.0, 8.5, 0.6, 3.5), Vector4(4.0, -10.5, 0.6, 3.5)]
	t.flats = [Vector3(-9.0, -7.4, 2.6), Vector3(11.0, -7.2, 2.4), Vector3(-3.6, 2.6, 1.0), Vector3(8.6, -1.6, 1.0)]
	w.npc_spots = {
		"fern": {"pos": Vector3(-3.6, 0, 2.6), "yaw": 0.6},
		"pemberton": {"pos": Vector3(8.6, 0, -1.6), "yaw": -1.9},
	}
	w.wild_spots = [Vector3(-9.0, 0, -7.0), Vector3(11.0, 0, -7.0), Vector3(-7.5, 0, 2.8), Vector3(5.0, 0, 3.5), Vector3(-4.5, 0, -2.5)]


static func decorate(w: DestinationWorld) -> void:
	var t := w.terrain
	var rng := w.rng
	# the footbridge over the woodland pond
	w.bridge(Vector2(1.05, 1.0), Vector2(-0.55, -2.65), 1.3)
	w.pond_water(0, Color(0.12, 0.3, 0.3), Color(0.45, 0.7, 0.62))
	w.pond_water(1, Color(0.1, 0.32, 0.35), Color(0.48, 0.75, 0.7))
	# lily pads on the stream pool
	for i in 7:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.4, 1.7)
		var lp := Vector3(8.6 + cos(a) * r, DestTerrain.WATER_Y + 0.02, 4.2 + sin(a) * r)
		w.k_world.add_cylinder(MeshKit.xf_at(lp, rng.randf() * TAU), 0.22, 0.22, 0.015, 10, Color(0.36, 0.6, 0.3))
		if i % 3 == 0:
			w.k_world.add_blob(MeshKit.xf_at(lp + Vector3(0, 0.05, 0)), Vector3(0.07, 0.05, 0.07), Color(0.98, 0.8, 0.86), 1, 0.2)
	# the fairy ring clearing (north-west)
	for i in 14:
		var a := TAU * i / 14.0
		var mp := Vector2(-9.0 + cos(a) * 2.0, -7.4 + sin(a) * 2.0)
		w.small_mushrooms(mp.x, mp.y, 2, Color(0.96, 0.96, 0.92) if i % 2 else Color(0.86, 0.3, 0.26))
	w.k_world.add_cylinder(MeshKit.xf_at(w.ground(-9.0, -7.4)), 0.5, 0.45, 0.45, 12, Color(0.5, 0.37, 0.26))
	w.k_world.add_cylinder(MeshKit.xf_at(w.ground(-9.0, -7.4) + Vector3(0, 0.45, 0)), 0.42, 0.42, 0.02, 12, Color(0.8, 0.66, 0.45))
	w.motes(26, Color(1.0, 0.92, 0.5), w.ground(-9.0, -7.4) + Vector3(0, 1.0, 0), Vector3(2.6, 0.8, 2.6), 0.04)
	# the old stone circle (north-east)
	for i in 7:
		var a := TAU * i / 7.0
		var sp := w.ground(11.0 + cos(a) * 2.0, -7.2 + sin(a) * 2.0)
		w.k_world.add_box(Transform3D(Basis(Vector3.UP, a).rotated(Vector3(cos(a), 0, sin(a)), rng.randf_range(-0.1, 0.1)), sp + Vector3(0, 0.55, 0)), Vector3(0.45, 1.2, 0.3), Color(0.6, 0.6, 0.58).lerp(Color(0.45, 0.58, 0.35), 0.25), 0.08)
		BuildUtil.box_collider(w.body, Transform3D(Basis(Vector3.UP, a), sp + Vector3(0, 0.55, 0)), Vector3(0.45, 1.2, 0.3))
	# Fern's plant-press table and Pemberton's tent
	var fp := w.ground(-4.6, 1.9)
	w.k_world.add_box(MeshKit.xf_at(fp + Vector3(0, 0.45, 0), 0.6), Vector3(1.2, 0.08, 0.7), BuildUtil.WOOD_LIGHT, 0.02)
	for sx in [-0.5, 0.5]:
		for sz in [-0.28, 0.28]:
			w.k_world.add_cylinder(MeshKit.xf_at(fp + Basis(Vector3.UP, 0.6) * Vector3(sx, 0, sz)), 0.04, 0.04, 0.45, 5, BuildUtil.WOOD_DARK)
	for i in 4:
		w.k_world.add_box(MeshKit.xf_at(fp + Vector3(-0.3 + i * 0.2, 0.52, 0), 0.6 + i * 0.2), Vector3(0.16, 0.04, 0.22), [Color(0.92, 0.88, 0.75), Color(0.5, 0.72, 0.4), Color(0.86, 0.55, 0.7), Color(0.92, 0.88, 0.75)][i], 0.01)
	BuildUtil.box_collider(w.body, MeshKit.xf_at(fp + Vector3(0, 0.3, 0), 0.6), Vector3(1.2, 0.6, 0.7))
	t.reserve(-4.6, 1.9, 0.9)
	var tp := w.ground(9.8, -0.4)
	var tk := MeshKit.new()
	tk.add_lathe(MeshKit.xf_at(tp, 0.4), [Vector2(1.1, 0.0), Vector2(0.75, 0.7), Vector2(0.05, 1.5)], 4, Color(0.86, 0.78, 0.6), func(_t2: float, y: float, _a: float) -> Color:
		return Color(0.86, 0.78, 0.6) if y > 0.12 else Color(0.62, 0.5, 0.36), false, false)
	tk.add_stick(tp + Vector3(0, 1.4, 0), tp + Vector3(0.2, 2.0, 0), 0.025, 0.02, BuildUtil.WOOD_DARK, 4)
	tk.add_box(MeshKit.xf_at(tp + Vector3(0.35, 1.85, 0)), Vector3(0.3, 0.18, 0.01), Color(0.86, 0.35, 0.3), 0.0)
	BuildUtil.mesh_node(w.props_root, tk, Materials.world(), "Tent")
	BuildUtil.cylinder_collider(w.body, tp, 0.9, 1.4)
	t.reserve(9.8, -0.4, 1.3)
	w.lantern_post(-2.6, 6.8, Color(1.0, 0.82, 0.5))
	w.lantern_post(3.0, 0.2, Color(1.0, 0.82, 0.5))
	# logs, rocks, mossy boulders
	w.log_pile(-6.2, -2.2, 0.4)
	w.log_pile(4.6, 6.6, -0.9, 1.8, 0.24)
	w.log_pile(-12.0, 4.8, 1.2, 2.0, 0.3)
	for i in 9:
		var rp := w.free_spot(0.6)
		if rp != Vector3.INF:
			w.rock(rp.x, rp.z, rng.randf_range(0.3, 0.7))
	# the trees: dense, layered woodland, thinning towards the paths
	var kinds := ["pine", "pine", "oak", "birch", "oak", "round"]
	var placed := 0
	var tries := 0
	while placed < (46 if not w.low else 30) and tries < 900:
		tries += 1
		var x := rng.randf_range(-t.a, t.a)
		var z := rng.randf_range(-t.b, t.b)
		if not t.is_free(x, z, 1.0) or Vector2(x, z - 6.0).length() < 4.5:
			continue
		w.tree(kinds[rng.randi() % kinds.size()], x, z, rng.randf_range(0.75, 1.25))
		placed += 1
	# bushes, ferns, flowers, small mushrooms, spots to search
	var fern := Color(0.3, 0.52, 0.26)
	for i in 34:
		var p := w.free_spot(0.4)
		if p == Vector3.INF:
			continue
		if i % 3 == 0:
			_fern(w, p, rng.randf_range(0.5, 0.9), fern)
		else:
			w.bush(p.x, p.z, rng.randf_range(0.45, 0.75), Color(0.3, 0.5, 0.24), [Color(0.55, 0.6, 0.95), Color(0, 0, 0, 0), Color(0.98, 0.98, 0.92)][i % 3])
		if i % 4 == 0:
			w.small_mushrooms(p.x + 0.7, p.z, 3, [Color(0.85, 0.25, 0.2), Color(0.95, 0.75, 0.35), Color(0.6, 0.45, 0.85)][i % 3], i % 8 == 0)
		if i < 18:
			w.spots.append({"pos": p, "sid": "", "item": "", "hide": "bush"})
	# bluebells along the path verges
	for i in 70:
		var x := rng.randf_range(-t.a, t.a)
		var z := rng.randf_range(-t.b, t.b)
		var pd := t.path_distance(x, z)
		if pd < 0.15 or pd > 1.2 or t.inside_margin(x, z) < 0.6 or t.pond_at(x, z) >= 0:
			continue
		var p := w.ground(x, z)
		w.k_foliage.add_stick(p, p + Vector3(0, 0.22, 0), 0.01, 0.008, Color(0.35, 0.55, 0.3), 3)
		w.k_foliage.add_blob(MeshKit.xf_at(p + Vector3(0, 0.22, 0)), Vector3(0.04, 0.05, 0.04), [Color(0.5, 0.55, 0.95), Color(0.98, 0.95, 0.9), Color(0.95, 0.75, 0.85)][i % 3], 0, 0.2)
	w.motes(40, Color(1.0, 0.95, 0.55), Vector3(0, 1.4, -1.0), Vector3(14.0, 1.2, 10.0), 0.035)
	w.scatter_grass(4200, Color(0.18, 0.34, 0.14), Color(0.52, 0.7, 0.32), Color(0.42, 0.5, 0.42), Color(0.5, 0.55, 0.38))
	# handcrafted discovery spots
	w.spots.append({"pos": w.ground(1.9, -2.2), "sid": "w_specs", "item": "lost_spectacles", "hide": "reeds"})
	w.spots.append({"pos": w.ground(12.2, -6.0), "sid": "w_totem", "item": "carved_totem", "hide": "stone"})
	w.spots.append({"pos": w.ground(-9.8, -6.8), "sid": "w_ring", "item": "fairy_lantern", "hide": "mushrooms"})
	w.spots.append({"pos": w.ground(-6.2, -1.6), "sid": "w_honey", "item": "honeycomb", "hide": "log"})


static func _fern(w: DestinationWorld, p: Vector3, s: float, col: Color) -> void:
	for f in 7:
		var a := TAU * f / 7.0 + w.rng.randf() * 0.4
		var tip := p + Vector3(cos(a) * 0.6 * s, 0.45 * s, sin(a) * 0.6 * s)
		w.k_foliage.add_stick(p + Vector3(0, 0.05, 0), tip, 0.05 * s, 0.01, col.lerp(Color(0.5, 0.7, 0.32), w.rng.randf() * 0.4), 3)
		w.k_foliage.add_blob(MeshKit.xf_at((p + tip) * 0.5 + Vector3(0, 0.12 * s, 0), -a), Vector3(0.3 * s, 0.03, 0.09 * s), col, 1, 0.3)
	w.terrain.reserve(p.x, p.z, 0.4 * s)
