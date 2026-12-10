class_name DestCaverns
extends RefCounted
## Crystal Caverns: a dark cave floor floating in a deep blue void, ringed
## by rock spires and stalagmites, lit by glowing crystal clusters,
## luminous pools and bioluminescent ferns. Opaline's egg nursery glows in
## an alcove. The strangest eggs turn up here.

const CRYSTAL := [Color(0.45, 0.95, 0.95), Color(0.75, 0.55, 1.0), Color(1.0, 0.55, 0.8), Color(0.55, 0.75, 1.0)]


static func layout(w: DestinationWorld) -> void:
	var t := w.terrain
	w.landing = Vector3(0.0, 0, 8.6)
	t.paths = [
		{"pts": [Vector2(0.0, 8.6), Vector2(-2.6, 4.6), Vector2(-1.0, 0.6), Vector2(2.8, -1.8), Vector2(6.4, -4.8)], "w": 1.6},
		{"pts": [Vector2(-1.0, 0.6), Vector2(-5.8, -0.4), Vector2(-9.6, -4.0)], "w": 1.4},
		{"pts": [Vector2(-2.6, 4.6), Vector2(-8.0, 5.4), Vector2(-11.0, 2.0)], "w": 1.3},
	]
	t.ponds = [Vector4(4.6, 2.6, 0.55, 2.3), Vector4(-6.0, -5.6, 0.5, 1.8), Vector4(9.6, 3.0, 0.5, 1.4)]
	t.hills = [Vector4(-10.0, -8.0, 1.2, 4.0), Vector4(11.0, -7.0, 1.0, 4.0), Vector4(1.0, -10.5, 1.3, 4.0)]
	t.flats = [Vector3(6.6, -5.0, 2.0)]
	w.npc_spots = {"opaline": {"pos": Vector3(6.2, 0, -4.2), "yaw": 2.8}}
	w.wild_spots = [Vector3(-9.0, 0, -3.0), Vector3(4.0, 0, -0.5), Vector3(-8.5, 0, 4.0), Vector3(10.0, 0, 0.0)]


static func decorate(w: DestinationWorld) -> void:
	var t := w.terrain
	var rng := w.rng
	w.pond_water(0, Color(0.05, 0.2, 0.35), Color(0.3, 0.85, 0.95), 1.6)
	w.pond_water(1, Color(0.15, 0.08, 0.3), Color(0.75, 0.5, 1.0), 1.3)
	w.pond_water(2, Color(0.05, 0.22, 0.3), Color(0.4, 0.95, 0.85), 1.0)
	# Opaline's nursery: a lantern-lit alcove with little egg cradles
	var np := w.ground(7.4, -5.8)
	for i in 5:
		var cp := np + Vector3(-1.2 + i * 0.6, 0, -0.3 + absf(i - 2) * 0.15)
		w.k_world.add_lathe(MeshKit.xf_at(cp), [Vector2(0.18, 0.0), Vector2(0.24, 0.12), Vector2(0.22, 0.16)], 10, Color(0.62, 0.48, 0.32), Callable(), true, false)
		var ec: Color = CRYSTAL[i % CRYSTAL.size()]
		ec.a = 0.35
		w.k_glow.add_lathe(MeshKit.xf_at(cp + Vector3(0, 0.1, 0)), Egg.profile(8).map(func(v: Vector2) -> Vector2: return Vector2(v.x * 0.3, v.y * 0.3 + 0.19)), 10, ec)
	w.add_light(np + Vector3(0, 1.2, 0.4), Color(1.0, 0.82, 0.6), 1.4, 5.0)
	w.lantern_post(5.2, -3.0, Color(1.0, 0.85, 0.6), false)
	t.reserve(7.4, -5.8, 1.6)
	# rock spires, stalagmites and arches around the rim
	var spires := 0
	for i in 40:
		var ang := TAU * i / 40.0 + rng.randf() * 0.1
		var er := t.edge_radius(ang)
		var back := sin(ang) < 0.2   # taller towards the far side (away from the camera)
		var r := er - rng.randf_range(0.6, 1.6)
		var x := cos(ang) * r
		var z := sin(ang) * r
		if t.path_distance(x, z) < 0.8 or Vector2(x - w.landing.x, z - w.landing.z).length() < 3.0:
			continue
		var h := rng.randf_range(2.5, 6.0) if back else rng.randf_range(0.6, 1.6)
		_spire(w, x, z, h, rng.randf_range(0.4, 0.8))
		spires += 1
	for i in 18:
		var p := w.free_spot(0.4)
		if p != Vector3.INF:
			_spire(w, p.x, p.z, rng.randf_range(0.4, 1.4), rng.randf_range(0.15, 0.3))
	# crystal clusters (lit) and glow ferns
	for i in 16:
		var p := w.free_spot(0.6)
		if p == Vector3.INF:
			continue
		var col: Color = CRYSTAL[i % CRYSTAL.size()]
		var s := rng.randf_range(0.7, 1.6)
		w.crystals(p.x, p.z, s, col)
		if i % 2 == 0:
			w.add_light(p + Vector3(0, s * 0.8, 0), col, 1.1, 3.5 + s)
		if i < 12:
			w.spots.append({"pos": p + Vector3(0.6, 0, 0.4), "sid": "", "item": "", "hide": "crystal"})
	for i in 20:
		var p := w.free_spot(0.3)
		if p == Vector3.INF:
			continue
		_glow_fern(w, p, rng.randf_range(0.4, 0.8), [Color(0.4, 1.0, 0.8), Color(0.6, 0.7, 1.0)][i % 2])
		if i % 3 == 0:
			w.small_mushrooms(p.x + 0.5, p.z, 3, Color(0.5, 0.9, 1.0), true)
	# glowing moss patches on the cave floor
	for i in 30:
		var p := w.free_spot(0.2)
		if p == Vector3.INF:
			continue
		var c := Color(0.35, 0.85, 0.6, 0.35)
		w.k_glow.add_blob(MeshKit.xf_at(p + Vector3(0, 0.01, 0), rng.randf() * TAU), Vector3(rng.randf_range(0.3, 0.7), 0.03, rng.randf_range(0.2, 0.5)), c, 1, 0.3, i)
	w.motes(50, Color(0.55, 0.9, 1.0), Vector3(0, 1.6, 0), Vector3(13.0, 1.6, 10.0), 0.035)
	w.motes(16, Color(0.85, 0.6, 1.0), Vector3(-6.0, 0.8, -5.6), Vector3(2.0, 0.6, 2.0), 0.03)
	w.spots.append({"pos": w.ground(-6.4, -3.4), "sid": "c_fossil", "item": "fossil_shell", "hide": "pool"})
	w.spots.append({"pos": w.ground(10.4, 1.4), "sid": "c_chime", "item": "crystal_windchime", "hide": "crystal"})
	w.spots.append({"pos": w.ground(-10.6, 1.0), "sid": "c_moon", "item": "moonstone", "hide": "crystal"})


static func _spire(w: DestinationWorld, x: float, z: float, h: float, r: float) -> void:
	var p := w.ground(x, z)
	var g := w.rng.randf_range(0.26, 0.36)
	var col := Color(g, g * 0.98, g * 1.12)
	var lean := Vector3(w.rng.randf_range(-0.1, 0.1), 1.0, w.rng.randf_range(-0.1, 0.1)).normalized()
	var k := MeshKit.new()
	k.add_lathe(Transform3D(MeshKit.basis_from_y(lean), p - Vector3(0, 0.1, 0)), [Vector2(r * 1.4, 0.0), Vector2(r, h * 0.3), Vector2(r * 0.6, h * 0.7), Vector2(0.02, h)], 7, col, func(_t: float, y: float, a: float) -> Color:
		return col.lerp(Color(0.3, 0.5, 0.6), 0.15 * (0.5 + 0.5 * sin(y * 4.0 + a * 3.0))), true, false)
	var node := Node3D.new()
	node.name = "Spire"
	w.props_root.add_child(node)
	var mi := BuildUtil.mesh_node(node, k, Materials.world(), "Rock")
	if w.fader and h > 2.0:
		w.fader.register(mi, p + Vector3(0, h * 0.5, 0), maxf(h * 0.5, r * 2.0))
	if r > 0.2:
		BuildUtil.cylinder_collider(w.body, p, r * 1.1, minf(h, 2.0))
	w.terrain.reserve(x, z, r * 1.5)
	# a crystal growing on some of the big ones
	if h > 2.0 and w.rng.randf() < 0.4:
		var c: Color = CRYSTAL[w.rng.randi() % CRYSTAL.size()]
		c.a = 0.7
		var cp := p + lean * h * 0.45 + Vector3(r * 0.7, 0, 0)
		w.k_glow.add_lathe(Transform3D(MeshKit.basis_from_y(Vector3(1, 1, 0).normalized()), cp), [Vector2(0.08, 0.0), Vector2(0.08, 0.3), Vector2(0.0, 0.45)], 6, c, Callable(), true, false)


static func _glow_fern(w: DestinationWorld, p: Vector3, s: float, col: Color) -> void:
	for f in 6:
		var a := TAU * f / 6.0 + w.rng.randf() * 0.4
		var tip := p + Vector3(cos(a) * 0.55 * s, 0.4 * s, sin(a) * 0.55 * s)
		var c := col
		c.a = 0.45
		w.k_glow.add_blob(MeshKit.xf_at((p + tip) * 0.5 + Vector3(0, 0.1 * s, 0), -a), Vector3(0.28 * s, 0.025, 0.07 * s), c, 1, 0.2)
		w.k_world.add_stick(p, tip, 0.02, 0.008, Color(0.2, 0.3, 0.32), 3)
	w.terrain.reserve(p.x, p.z, 0.35 * s)
