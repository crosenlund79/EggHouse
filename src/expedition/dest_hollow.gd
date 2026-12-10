class_name DestHollow
extends RefCounted
## Mushroom Hollow: oversized, colourful mushrooms around a sunken fairy
## pool, spiral plants and glowing bulbs, Morel's mushroom house, drifting
## pink spores. Curious and a little magical.

const CAPS := [Color(0.9, 0.32, 0.4), Color(0.62, 0.42, 0.88), Color(0.35, 0.72, 0.78), Color(0.98, 0.62, 0.3), Color(0.95, 0.5, 0.72)]


static func layout(w: DestinationWorld) -> void:
	var t := w.terrain
	w.landing = Vector3(-1.0, 0, 9.0)
	t.paths = [
		{"pts": [Vector2(-1.0, 9.0), Vector2(1.5, 5.0), Vector2(4.6, 3.6), Vector2(6.6, 0.0), Vector2(4.8, -4.4), Vector2(0.6, -6.6), Vector2(-4.4, -5.6), Vector2(-7.2, -2.0), Vector2(-5.8, 2.6), Vector2(-2.2, 4.2), Vector2(1.5, 5.0)], "w": 1.6},
		{"pts": [Vector2(6.6, 0.0), Vector2(10.4, 1.6), Vector2(13.0, 4.6)], "w": 1.3},
		{"pts": [Vector2(-7.2, -2.0), Vector2(-11.4, -3.4)], "w": 1.3},
	]
	t.ponds = [Vector4(-0.4, -0.6, 0.6, 2.4)]
	t.hills = [Vector4(-11.0, 7.0, 0.8, 4.0), Vector4(11.5, -7.5, 1.0, 4.5), Vector4(0.0, -11.0, 0.7, 3.5)]
	t.flats = [Vector3(-10.0, -5.6, 2.2), Vector3(12.4, 5.0, 1.8)]
	w.npc_spots = {"morel": {"pos": Vector3(-8.6, 0, -3.2), "yaw": 1.2}}
	w.wild_spots = [Vector3(12.4, 0, 5.0), Vector3(-3.5, 0, 0.5), Vector3(5.0, 0, -6.5), Vector3(-9.0, 0, 4.0)]


static func decorate(w: DestinationWorld) -> void:
	var t := w.terrain
	var rng := w.rng
	w.pond_water(0, Color(0.25, 0.18, 0.45), Color(0.6, 0.85, 0.9), 1.0)
	# Morel's mushroom house: a giant mushroom with a door and windows
	var hp := Vector2(-10.0, -5.6)
	w.giant_mushroom(hp.x, hp.y, 3.2, Color(0.88, 0.3, 0.32))
	var door := w.ground(hp.x + 0.75, hp.y + 0.55)
	w.k_world.add_box(MeshKit.xf_at(door + Vector3(0, 0.45, 0), 1.0), Vector3(0.45, 0.85, 0.06), BuildUtil.WOOD_DARK, 0.03)
	var wc := Color(1.0, 0.82, 0.5, 0.5)
	w.k_glow.add_blob(MeshKit.xf_at(w.ground(hp.x + 0.35, hp.y + 0.9) + Vector3(0, 1.4, 0)), Vector3(0.14, 0.14, 0.05), wc, 1, 0.0)
	w.k_glow.add_blob(MeshKit.xf_at(w.ground(hp.x + 0.9, hp.y + 0.2) + Vector3(0, 1.9, 0)), Vector3(0.12, 0.12, 0.05), wc, 1, 0.0)
	w.add_light(w.ground(hp.x + 1.2, hp.y + 1.0) + Vector3(0, 1.4, 0), Color(1.0, 0.7, 0.5), 1.0, 4.0)
	# a little basket of finds by the door
	BuildUtil.crate(w.k_world, MeshKit.xf_at(w.ground(-8.0, -4.4) + Vector3(0, 0.2, 0), 0.4), 0.4)
	for i in 4:
		w.k_world.add_blob(MeshKit.xf_at(w.ground(-8.0, -4.4) + Vector3(-0.1 + i * 0.07, 0.42, 0)), Vector3(0.07, 0.05, 0.07), CAPS[i], 1, 0.1)
	# a ring of giant mushrooms around the fairy pool
	for i in 7:
		var a := TAU * i / 7.0 + 0.3
		var x := -0.4 + cos(a) * 4.0
		var z := -0.6 + sin(a) * 4.0
		if t.path_distance(x, z) < 0.6 or Vector2(x - w.landing.x, z - w.landing.z).length() < 3.5:
			continue
		w.giant_mushroom(x, z, rng.randf_range(1.6, 2.8), CAPS[i % CAPS.size()], Color(1, 0.97, 0.9), i % 2 == 0)
	# towering mushrooms around the rim and smaller ones everywhere
	var placed := 0
	var tries := 0
	while placed < (16 if not w.low else 11) and tries < 600:
		tries += 1
		var x := rng.randf_range(-t.a, t.a)
		var z := rng.randf_range(-t.b, t.b)
		if not t.is_free(x, z, 1.1) or Vector2(x - w.landing.x, z - w.landing.z).length() < 4.0:
			continue
		var h := rng.randf_range(1.6, 4.6) if t.inside_margin(x, z) < 6.0 else rng.randf_range(1.2, 2.6)
		w.giant_mushroom(x, z, h, CAPS[rng.randi() % CAPS.size()], Color(1, 0.97, 0.9), rng.randf() < 0.3)
		placed += 1
	for i in 22:
		var p := w.free_spot(0.35)
		if p == Vector3.INF:
			continue
		match i % 4:
			0:
				_spiral_plant(w, p, rng.randf_range(0.6, 1.1))
			1:
				_glow_bulbs(w, p)
			2:
				w.small_mushrooms(p.x, p.z, 4, CAPS[rng.randi() % CAPS.size()], rng.randf() < 0.4)
			3:
				w.bush(p.x, p.z, rng.randf_range(0.4, 0.65), Color(0.42, 0.5, 0.36), Color(0.95, 0.7, 0.9))
		if i < 16:
			w.spots.append({"pos": p, "sid": "", "item": "", "hide": "mushrooms"})
	for i in 6:
		var rp := w.free_spot(0.5)
		if rp != Vector3.INF:
			w.rock(rp.x, rp.z, rng.randf_range(0.3, 0.6), Color(0.62, 0.56, 0.6), Color(0.62, 0.5, 0.7))
	w.lantern_post(2.8, 6.4, Color(1.0, 0.6, 0.8))
	w.lantern_post(7.6, -2.0, Color(0.7, 0.85, 1.0))
	w.motes(46, Color(1.0, 0.7, 0.9), Vector3(0, 1.6, 0), Vector3(14.0, 1.5, 11.0), 0.04)
	w.motes(20, Color(0.7, 0.95, 1.0), Vector3(-0.4, 0.6, -0.6), Vector3(2.6, 0.5, 2.6), 0.03)
	w.scatter_grass(3200, Color(0.24, 0.3, 0.26), Color(0.62, 0.7, 0.5), Color(0.5, 0.45, 0.5), Color(0.56, 0.5, 0.42))
	w.spots.append({"pos": w.ground(12.4, 5.0), "sid": "h_puffball", "item": "bouncy_puffball", "hide": "mushrooms"})
	w.spots.append({"pos": w.ground(3.2, -2.4), "sid": "h_truffle", "item": "truffle", "hide": "roots"})
	w.spots.append({"pos": w.ground(-4.4, -3.2), "sid": "h_cup", "item": "ancient_egg_cup", "hide": "pool"})


## A curly fiddlehead-like plant with a bright bud.
static func _spiral_plant(w: DestinationWorld, p: Vector3, s: float) -> void:
	var col := Color(0.42, 0.68, 0.48)
	for f in 3:
		var a := TAU * f / 3.0 + w.rng.randf()
		var prev := p
		for i in 7:
			var tt := float(i + 1) / 7.0
			var r := 0.25 * s * (1.0 - tt) + 0.06
			var q := p + Vector3(cos(a + tt * 5.0) * r, tt * 0.9 * s, sin(a + tt * 5.0) * r)
			w.k_foliage.add_stick(prev, q, 0.035 * s * (1.2 - tt), 0.03 * s * (1.2 - tt), col, 4)
			prev = q
		var bud := Color(0.98, 0.55, 0.75) if f % 2 == 0 else Color(0.7, 0.9, 1.0)
		bud.a = 0.6
		w.k_glow.add_blob(MeshKit.xf_at(prev), Vector3(0.06, 0.06, 0.06) * s, bud, 1, 0.1)
	w.terrain.reserve(p.x, p.z, 0.4 * s)


## Bulbous glowing pods on stalks.
static func _glow_bulbs(w: DestinationWorld, p: Vector3) -> void:
	for i in 5:
		var q := p + Vector3(w.rng.randf_range(-0.3, 0.3), 0, w.rng.randf_range(-0.3, 0.3))
		var h := w.rng.randf_range(0.25, 0.6)
		w.k_foliage.add_stick(q, q + Vector3(0, h, 0), 0.02, 0.015, Color(0.36, 0.5, 0.36), 4)
		var c := Color(0.55, 1.0, 0.85) if i % 2 == 0 else Color(1.0, 0.85, 0.5)
		c.a = 0.7
		w.k_glow.add_blob(MeshKit.xf_at(q + Vector3(0, h, 0)), Vector3(0.07, 0.09, 0.07), c, 1, 0.05)
	w.terrain.reserve(p.x, p.z, 0.4)
