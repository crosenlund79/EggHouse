class_name DestVillage
extends RefCounted
## Wandering Village: crooked cottages around a cobbled square with a
## fountain, market stalls under bunting, vegetable patches behind picket
## fences, lantern posts and a curiosity shop. Busy, warm and friendly.

const ROOFS := [Color(0.78, 0.36, 0.28), Color(0.36, 0.5, 0.62), Color(0.5, 0.6, 0.38), Color(0.66, 0.42, 0.58), Color(0.86, 0.6, 0.3)]
const WALLS := [Color(0.96, 0.9, 0.78), Color(0.92, 0.85, 0.72), Color(0.98, 0.94, 0.86), Color(0.9, 0.82, 0.7)]
const HOUSES := [
	[-8.6, -6.2, 0.4, Vector2(3.2, 2.6)],
	[-1.6, -8.4, -0.1, Vector2(3.0, 2.4)],
	[5.6, -7.6, -0.35, Vector2(3.4, 2.6)],
	[11.4, -2.6, -1.2, Vector2(2.8, 2.4)],
	[-12.4, 0.6, 1.3, Vector2(2.8, 2.2)],
]


static func layout(w: DestinationWorld) -> void:
	var t := w.terrain
	w.landing = Vector3(0.0, 0, 9.0)
	t.paths = [
		{"pts": [Vector2(0.0, 9.0), Vector2(0.4, 5.0), Vector2(0.0, 1.2)], "w": 2.0},
		{"pts": [Vector2(-3.0, -1.0), Vector2(-6.6, -3.8), Vector2(-8.4, -4.6)], "w": 1.6},
		{"pts": [Vector2(-0.4, -3.6), Vector2(-1.4, -6.8)], "w": 1.5},
		{"pts": [Vector2(2.6, -2.0), Vector2(5.0, -5.6)], "w": 1.5},
		{"pts": [Vector2(3.4, -0.6), Vector2(7.6, -1.6), Vector2(10.0, -2.2)], "w": 1.5},
		{"pts": [Vector2(-3.4, 0.4), Vector2(-7.6, 1.2), Vector2(-10.8, 0.8)], "w": 1.5},
	]
	t.hills = [Vector4(-13.0, 8.0, 0.6, 4.0), Vector4(13.5, 7.5, 0.5, 3.5), Vector4(13.0, -9.0, 0.5, 3.5)]
	t.flats = [Vector3(0.0, -1.2, 3.6)]
	for h: Array in HOUSES:
		var sz: Vector2 = h[3]
		t.flats.append(Vector3(h[0], h[1], maxf(sz.x, sz.y) * 0.6))
	t.flats.append(Vector3(6.6, 3.4, 2.4))
	t.flats.append(Vector3(-7.6, 5.2, 2.6))
	w.npc_spots = {
		"mabel": {"pos": Vector3(4.4, 0, 1.6), "yaw": -2.2},
		"turnip": {"pos": Vector3(-6.0, 0, 3.4), "yaw": 2.6},
		"curio": {"pos": Vector3(4.4, 0, -5.2), "yaw": -0.2},
	}
	w.wild_spots = [Vector3(9.0, 0, 6.0), Vector3(-10.0, 0, 6.5), Vector3(-4.0, 0, 6.5)]


static func decorate(w: DestinationWorld) -> void:
	var rng := w.rng
	# the square: cobbles and a fountain
	var sq := w.ground(0.0, -1.2)
	for i in 120:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 3.4
		var cp := sq + Vector3(cos(a) * r, 0.01, sin(a) * r)
		var g := rng.randf_range(0.66, 0.78)
		w.k_world.add_box(MeshKit.xf_at(cp, rng.randf() * TAU), Vector3(0.34, 0.03, 0.26), Color(g, g * 0.97, g * 0.92), 0.01)
	var fk := MeshKit.new()
	fk.add_lathe(MeshKit.xf_at(sq), [Vector2(1.1, 0.0), Vector2(1.15, 0.45), Vector2(0.95, 0.5)], 18, BuildUtil.STONE, Callable(), false, true)
	fk.add_cylinder(MeshKit.xf_at(sq + Vector3(0, 0.45, 0)), 0.22, 0.18, 0.9, 10, BuildUtil.STONE_DARK)
	fk.add_lathe(MeshKit.xf_at(sq + Vector3(0, 1.25, 0)), [Vector2(0.5, 0.0), Vector2(0.45, 0.12), Vector2(0.15, 0.16)], 14, BuildUtil.STONE, Callable(), true, false)
	BuildUtil.mesh_node(w.props_root, fk, Materials.world(), "Fountain")
	var wm := Materials.water()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.98
	disc.bottom_radius = 0.98
	disc.height = 0.02
	disc.material = wm
	var wmi := MeshInstance3D.new()
	wmi.mesh = disc
	wmi.position = sq + Vector3(0, 0.38, 0)
	w.add_child(wmi)
	BuildUtil.cylinder_collider(w.body, sq, 1.15, 0.5)
	w.terrain.reserve(0.0, -1.2, 1.4)
	# cottages
	for i in HOUSES.size():
		var h: Array = HOUSES[i]
		w.cottage(h[0], h[1], h[2], h[3], WALLS[i % WALLS.size()], ROOFS[i % ROOFS.size()], rng.randf_range(1.5, 1.9))
	# Curio's curiosity shop sign
	var sp := w.ground(4.0, -5.9)
	w.k_world.add_cylinder(MeshKit.xf_at(sp), 0.05, 0.05, 1.6, 6, BuildUtil.WOOD_DARK)
	w.k_world.add_box(MeshKit.xf_at(sp + Vector3(0, 1.45, 0), -0.3), Vector3(0.9, 0.4, 0.06), Color(0.34, 0.24, 0.42), 0.03)
	w.k_world.add_blob(MeshKit.xf_at(sp + Vector3(0, 1.45, 0.05)), Vector3(0.1, 0.14, 0.03), Color(0.98, 0.85, 0.4), 1, 0.0)
	# market stalls
	w.stall(5.4, 2.4, -0.9, Color(0.86, 0.36, 0.32), [Color(0.95, 0.5, 0.2), Color(0.55, 0.78, 0.4), Color(0.9, 0.25, 0.2), Color(0.98, 0.8, 0.3)])
	w.stall(-4.4, -3.6, 0.6, Color(0.36, 0.55, 0.78), [Color(0.7, 0.55, 0.9), Color(0.9, 0.8, 0.5), Color(0.5, 0.75, 0.85)])
	w.stall(3.8, -3.2, -0.2, Color(0.95, 0.7, 0.3), [Color(0.85, 0.4, 0.3), Color(0.98, 0.95, 0.85)])
	# bunting strung across the square
	var poles := [w.ground(-3.6, 2.4), w.ground(3.6, 2.2), w.ground(3.4, -4.6), w.ground(-3.4, -4.4)]
	for p: Vector3 in poles:
		w.k_world.add_cylinder(MeshKit.xf_at(p), 0.05, 0.045, 2.6, 6, BuildUtil.WOOD_DARK)
	var flags := [Color(0.9, 0.35, 0.3), Color(0.98, 0.8, 0.3), Color(0.35, 0.65, 0.85), Color(0.5, 0.78, 0.45), Color(0.95, 0.6, 0.75)]
	for i in 4:
		var a: Vector3 = poles[i] + Vector3(0, 2.5, 0)
		var b: Vector3 = poles[(i + 2) % 4 if i < 2 else (i + 1) % 4] + Vector3(0, 2.5, 0)
		var n := int(a.distance_to(b) / 0.45)
		for j in n:
			var tt := (j + 0.5) / n
			var q := a.lerp(b, tt) - Vector3(0, sin(tt * PI) * 0.5, 0)
			var dir := (b - a).normalized()
			w.k_world.add_tri(Transform3D(Basis(), q), dir * -0.12, dir * 0.12, Vector3(0, -0.26, 0), flags[j % flags.size()])
			w.k_world.add_tri(Transform3D(Basis(), q), dir * 0.12, dir * -0.12, Vector3(0, -0.26, 0), flags[j % flags.size()])
	# Turnip's vegetable patch and a second garden
	for g in [[Vector2(-7.6, 5.2), 2.4], [Vector2(6.6, 3.4), 2.2]]:
		var c: Vector2 = g[0]
		var r: float = g[1]
		w.fence(c + Vector2(-r, -r), c + Vector2(r, -r))
		w.fence(c + Vector2(r, -r), c + Vector2(r, r))
		w.fence(c + Vector2(-r, r), c + Vector2(-r, -r))
		for row in 3:
			var rp := w.ground(c.x - r * 0.6 + row * r * 0.6, c.y)
			w.k_world.add_box(MeshKit.xf_at(rp + Vector3(0, 0.08, 0)), Vector3(0.6, 0.16, r * 1.4), Color(0.4, 0.27, 0.18), 0.04)
			for v in 4:
				var vp := rp + Vector3(0, 0.18, -r * 0.55 + v * r * 0.37)
				w.k_foliage.add_blob(MeshKit.xf_at(vp), Vector3(0.14, 0.1, 0.14), [Color(0.5, 0.75, 0.4), Color(0.6, 0.82, 0.45)][v % 2], 1, 0.25, v)
	# scarecrow in Turnip's patch
	var sc := w.ground(-8.4, 6.0)
	w.k_world.add_stick(sc, sc + Vector3(0, 1.6, 0), 0.04, 0.04, BuildUtil.WOOD_DARK, 5)
	w.k_world.add_stick(sc + Vector3(-0.55, 1.2, 0), sc + Vector3(0.55, 1.2, 0), 0.03, 0.03, BuildUtil.WOOD_DARK, 5)
	w.k_world.add_box(MeshKit.xf_at(sc + Vector3(0, 1.1, 0)), Vector3(0.5, 0.45, 0.22), Color(0.7, 0.45, 0.35), 0.06)
	w.k_world.add_blob(MeshKit.xf_at(sc + Vector3(0, 1.55, 0)), Vector3(0.16, 0.17, 0.16), Color(0.92, 0.82, 0.6), 1, 0.1)
	w.k_world.add_lathe(MeshKit.xf_at(sc + Vector3(0, 1.66, 0)), [Vector2(0.3, 0.0), Vector2(0.14, 0.04), Vector2(0.12, 0.18), Vector2(0.0, 0.2)], 10, Color(0.85, 0.72, 0.42))
	# lanterns, barrels, crates, trees and flowers
	for lp in [Vector2(-2.2, 4.6), Vector2(2.4, 5.6), Vector2(-4.2, -6.4), Vector2(7.0, -4.0), Vector2(-9.6, -2.2), Vector2(9.2, 0.2)]:
		w.lantern_post(lp.x, lp.y, Color(1.0, 0.8, 0.5), rng.randf() < 0.6)
	for i in 8:
		var p := w.free_spot(0.4, 40, Rect2(-10, -6, 20, 10))
		if p == Vector3.INF:
			continue
		if i % 2 == 0:
			w.k_world.add_lathe(MeshKit.xf_at(p), [Vector2(0.22, 0.0), Vector2(0.27, 0.3), Vector2(0.22, 0.6)], 10, BuildUtil.WOOD, Callable(), true, true)
			BuildUtil.cylinder_collider(w.body, p, 0.26, 0.6)
		else:
			BuildUtil.crate(w.k_world, MeshKit.xf_at(p + Vector3(0, 0.25, 0), rng.randf() * TAU), 0.5)
			BuildUtil.box_collider(w.body, MeshKit.xf_at(p + Vector3(0, 0.25, 0)), Vector3(0.5, 0.5, 0.5))
		w.terrain.reserve(p.x, p.z, 0.45)
		w.spots.append({"pos": p + Vector3(0.5, 0, 0.3), "sid": "", "item": "", "hide": "crate"})
	var kinds := ["oak", "birch", "round"]
	var placed := 0
	var tries := 0
	while placed < 16 and tries < 400:
		tries += 1
		var x := rng.randf_range(-w.terrain.a, w.terrain.a)
		var z := rng.randf_range(-w.terrain.b, w.terrain.b)
		if w.terrain.inside_margin(x, z) > 4.5 or not w.terrain.is_free(x, z, 1.0):
			continue
		w.tree(kinds[rng.randi() % kinds.size()], x, z, rng.randf_range(0.8, 1.1))
		placed += 1
	for i in 16:
		var p := w.free_spot(0.4)
		if p == Vector3.INF:
			continue
		w.bush(p.x, p.z, rng.randf_range(0.4, 0.6), Color(0.36, 0.56, 0.28), [Color(0.95, 0.6, 0.7), Color(0.98, 0.9, 0.5), Color(0.7, 0.65, 0.98)][i % 3])
		if i < 8:
			w.spots.append({"pos": p, "sid": "", "item": "", "hide": "bush"})
	w.scatter_grass(3600, Color(0.24, 0.42, 0.16), Color(0.7, 0.82, 0.38))
	w.spots.append({"pos": w.ground(-12.4, 3.0), "sid": "v_chart", "item": "star_chart", "hide": "crate"})
	w.spots.append({"pos": w.ground(10.6, 4.0), "sid": "v_kettle", "item": "spinning_top", "hide": "bush"})
