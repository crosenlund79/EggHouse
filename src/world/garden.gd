class_name Garden
extends RefCounted
## The vegetable garden: raised beds with crops at different growth stages,
## pumpkins, a scarecrow and a picket fence with an open gate.

const L := preload("res://src/world/layout.gd")
const U := preload("res://src/world/build_util.gd")
## Raised beds: [centre, crop]. Milestone 002 turns each into a GardenPlot.
const BEDS := [
	[Vector3(-11.6, 0, 3.0), "carrot"],
	[Vector3(-11.6, 0, 4.9), "cabbage"],
	[Vector3(-11.6, 0, 6.8), "lettuce"],
	[Vector3(-8.4, 0, 6.8), "tomato"],
	[Vector3(-8.4, 0, 3.0), "radish"],
]


static func bed_size(c: Vector3) -> Vector2:
	return Vector2(1.9, 1.2) if c.x > -10.0 else Vector2(2.6, 1.2)


static func build(parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "Garden"
	parent.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 555
	var k := MeshKit.new()
	var plants := MeshKit.new()
	var body := U.static_body(root)
	var r := L.GARDEN_RECT
	# raised beds; their crops are living GardenPlots (Milestone 002)
	for b in BEDS:
		var c: Vector3 = b[0]
		var size := bed_size(c)
		_bed(k, c, size)
		U.box_collider(body, MeshKit.xf_at(c + Vector3(0, 0.18, 0)), Vector3(size.x + 0.1, 0.36, size.y + 0.1))
	# pumpkin patch on the ground
	for i in 4:
		var p := Vector3(-8.6 + (i % 2) * 0.9 + rng.randf_range(-0.1, 0.1), 0, 4.6 + (i / 2) * 0.8)
		var s := rng.randf_range(0.6, 1.0) * (0.5 if i == 3 else 1.0)
		_pumpkin(k, plants, p, s, rng)
		U.sphere_collider(body, p + Vector3(0, 0.18 * s, 0), 0.28 * s)
	# scarecrow
	_scarecrow(k, plants, Vector3(-10.0, 0, 8.0), rng)
	U.cylinder_collider(body, Vector3(-10.0, 0, 8.0), 0.15, 2.0)
	# picket fence with a gate opening on the east side, facing the plaza path
	var gate := Vector2(r.end.x, 4.7)
	var corners := [Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y), Vector2(r.position.x, r.end.y)]
	for side in 4:
		var a: Vector2 = corners[side]
		var b: Vector2 = corners[(side + 1) % 4]
		Props.fence_line(k, body, a, b, rng, gate if side == 1 else Vector2.INF, 1.2)
	# compost heap and tools leaning on the fence
	var cp := Vector3(-13.0, 0, 7.8)
	for i in 5:
		k.add_blob(MeshKit.xf_at(cp + Vector3(rng.randf_range(-0.2, 0.2), 0.12 + i * 0.03, rng.randf_range(-0.2, 0.2))), Vector3(0.35, 0.2, 0.3), U.vary(Color(0.4, 0.3, 0.2), rng), 1, 0.3, i)
	Props.rake(k, Vector3(-6.6, 0, 2.2), 0.3)
	Props.shovel(k, Vector3(-6.5, 0, 7.6), -0.25)
	U.watering_can(k, MeshKit.xf_at(Vector3(-9.9, 0, 3.9), 0.8), Color(0.85, 0.55, 0.32))
	U.bucket(k, MeshKit.xf_at(Vector3(-10.0, 0, 5.85)), 0.28)
	U.mesh_node(root, k, Materials.world(), "GardenSolid")
	U.mesh_node(root, plants, Materials.foliage(), "Crops")


static func _bed(k: MeshKit, c: Vector3, size: Vector2) -> void:
	var h := 0.34
	for sz in [-1.0, 1.0]:
		k.add_box(MeshKit.xf_at(c + Vector3(0, h * 0.5, sz * size.y * 0.5)), Vector3(size.x + 0.1, h, 0.1), U.WOOD, 0.025)
		k.add_box(MeshKit.xf_at(c + Vector3(0, h * 0.5 - 0.08, sz * (size.y * 0.5 + 0.005))), Vector3(size.x + 0.12, 0.02, 0.1), U.WOOD_DARK, 0.0)
	for sx in [-1.0, 1.0]:
		k.add_box(MeshKit.xf_at(c + Vector3(sx * size.x * 0.5, h * 0.5, 0)), Vector3(0.1, h, size.y), U.WOOD, 0.025)
		for sz in [-1.0, 1.0]:
			k.add_box(MeshKit.xf_at(c + Vector3(sx * size.x * 0.5, h * 0.5 + 0.02, sz * size.y * 0.5)), Vector3(0.14, h + 0.06, 0.14), U.WOOD_DARK, 0.03)
	k.add_blob(MeshKit.xf_at(c + Vector3(0, h - 0.04, 0)), Vector3(size.x * 0.5, 0.06, size.y * 0.5), U.SOIL, 2, 0.15, int(c.z * 10), 0.0, 0.5)
	# furrows
	for row in 2:
		k.add_blob(MeshKit.xf_at(c + Vector3(0, h + 0.0, -0.27 + row * 0.54)), Vector3(size.x * 0.47, 0.05, 0.12), U.SOIL.darkened(0.1), 1, 0.2, row)


static func _crop(plants: MeshKit, k: MeshKit, kind: String, p: Vector3, stage: float, rng: RandomNumberGenerator) -> void:
	var s := lerpf(0.35, 1.0, stage)
	match kind:
		"carrot", "radish":
			for i in 6:
				var a := TAU * i / 6.0 + rng.randf() * 0.3
				var tip := p + Vector3(cos(a) * 0.08, 0.22 + rng.randf() * 0.06, sin(a) * 0.08) * s
				plants.add_stick(p, tip, 0.012, 0.006, Color(0.4, 0.66, 0.28, 0.8), 3)
				plants.add_blob(MeshKit.xf_at(tip), Vector3(0.04, 0.03, 0.04) * s, Color(0.45, 0.7, 0.3, 1.0), 1, 0.3, i)
			if stage > 0.5:
				var root_col := Color(0.95, 0.52, 0.18) if kind == "carrot" else Color(0.9, 0.25, 0.38)
				var rr := 0.04 if kind == "carrot" else 0.055
				k.add_lathe(MeshKit.xf_at(p + Vector3(0, -0.02, 0)), [Vector2(rr * s, 0), Vector2((rr + 0.01) * s, 0.04), Vector2(0.0, 0.05)], 8, root_col)
		"cabbage":
			for layer in 3:
				var rr := (0.2 - layer * 0.05) * s
				plants.add_blob(MeshKit.xf_at(p + Vector3(0, 0.06 + layer * 0.04, 0) * s, rng.randf() * TAU), Vector3(rr, rr * 0.75, rr), Color(0.55, 0.72, 0.55).lerp(Color(0.72, 0.85, 0.62), layer / 2.0), 2 if layer == 0 else 1, 0.25, rng.randi() % 99, 0.3)
		"lettuce":
			for i in 5:
				var a := TAU * i / 5.0
				plants.add_blob(Transform3D(Basis(Vector3(sin(a), 0, -cos(a)), 0.6), p + Vector3(cos(a) * 0.07, 0.07, sin(a) * 0.07) * s), Vector3(0.1, 0.03, 0.07) * s, Color(0.55, 0.8, 0.35), 1, 0.3, i, 0.6)
			plants.add_blob(MeshKit.xf_at(p + Vector3(0, 0.08, 0) * s), Vector3(0.07, 0.06, 0.07) * s, Color(0.7, 0.88, 0.45), 1, 0.3, 3, 0.4)
		"tomato":
			k.add_stick(p, p + Vector3(0, 0.75, 0), 0.015, 0.012, U.WOOD_LIGHT, 4)
			for i in 4:
				plants.add_blob(MeshKit.xf_at(p + Vector3(rng.randf_range(-0.08, 0.08), 0.15 + i * 0.13, rng.randf_range(-0.08, 0.08)) * Vector3(1, s, 1)), Vector3(0.11, 0.08, 0.11) * s, U.vary(Color(0.32, 0.55, 0.25), rng), 1, 0.3, i, 0.6)
			if stage > 0.3:
				for i in 4:
					var ripe := stage > 0.6 or i % 2 == 0
					plants.add_blob(MeshKit.xf_at(p + Vector3(rng.randf_range(-0.1, 0.1), rng.randf_range(0.2, 0.55) * s, rng.randf_range(-0.1, 0.1))), Vector3(0.04, 0.04, 0.04), Color(0.9, 0.22, 0.15, 0.5) if ripe else Color(0.6, 0.78, 0.3, 0.5), 1, 0.0, i)
		"sunroot":
			for i in 5:
				var a := TAU * i / 5.0 + rng.randf() * 0.3
				var tip := p + Vector3(cos(a) * 0.1, 0.26 + rng.randf() * 0.08, sin(a) * 0.1) * s
				plants.add_stick(p, tip, 0.014, 0.008, Color(0.5, 0.62, 0.25, 0.8), 3)
				plants.add_blob(MeshKit.xf_at(tip), Vector3(0.05, 0.02, 0.05) * s, Color(0.62, 0.7, 0.28, 1.0), 1, 0.2, i)
			if stage > 0.5:
				k.add_blob(MeshKit.xf_at(p + Vector3(0, 0.02, 0)), Vector3(0.08, 0.05, 0.07) * s, Color(0.98, 0.74, 0.25), 1, 0.3, 4)
		"glowberry":
			plants.add_blob(MeshKit.xf_at(p + Vector3(0, 0.12, 0) * s), Vector3(0.14, 0.12, 0.14) * s, Color(0.28, 0.5, 0.42), 1, 0.3, 2, 0.3)
			if stage > 0.4:
				for i in 6:
					var a := TAU * i / 6.0
					plants.add_blob(MeshKit.xf_at(p + Vector3(cos(a) * 0.12, 0.14 + (i % 2) * 0.05, sin(a) * 0.12) * s), Vector3.ONE * 0.03, Color(0.5, 0.9, 1.0, 0.0), 1, 0.0, i)
		"moonbean":
			k.add_stick(p, p + Vector3(0, 0.6, 0) * s, 0.012, 0.01, Color(0.7, 0.6, 0.45), 4)
			for i in 5:
				plants.add_blob(MeshKit.xf_at(p + Vector3(sin(i * 2.1) * 0.07, 0.12 + i * 0.1, cos(i * 2.1) * 0.07) * Vector3(1, s, 1)), Vector3(0.07, 0.03, 0.05) * s, Color(0.55, 0.68, 0.6), 1, 0.2, i, 0.6)
			if stage > 0.5:
				for i in 3:
					plants.add_blob(MeshKit.xf_at(p + Vector3(0.06, 0.2 + i * 0.12, 0) * Vector3(1, s, 1)), Vector3(0.025, 0.07, 0.02), Color(0.85, 0.83, 1.0, 1.0), 1, 0.0, i)
		"puffcap":
			for i in 3:
				var q := p + Vector3(rng.randf_range(-0.09, 0.09), 0, rng.randf_range(-0.09, 0.09))
				var h := (0.06 + rng.randf() * 0.06) * s
				k.add_cylinder(MeshKit.xf_at(q), 0.022 * s, 0.018 * s, h, 6, Color(0.96, 0.93, 0.86))
				k.add_lathe(MeshKit.xf_at(q + Vector3(0, h, 0)), [Vector2(0.07 * s, 0), Vector2(0.065 * s, 0.03 * s), Vector2(0.0, 0.06 * s)], 10, Color(0.92, 0.5, 0.5), Callable(), true, false)
		"sprout":
			var n := 1 + int(stage * 2)
			for i in n:
				var q := p + Vector3(rng.randf_range(-0.08, 0.08), 0, rng.randf_range(-0.08, 0.08))
				plants.add_stick(q, q + Vector3(0, 0.06 + stage * 0.06, 0), 0.006, 0.005, Color(0.5, 0.72, 0.3, 0.5), 3)
				for sx in [-1.0, 1.0]:
					plants.add_blob(MeshKit.xf_at(q + Vector3(sx * 0.025, 0.07 + stage * 0.06, 0), 0.0, Vector3.ONE, Vector3(0, 0, sx * 0.4)), Vector3(0.03, 0.006, 0.018), Color(0.55, 0.8, 0.35, 1.0), 1, 0.0, i)


static func _pumpkin(k: MeshKit, plants: MeshKit, p: Vector3, s: float, rng: RandomNumberGenerator) -> void:
	var prof := [Vector2(0.05, 0.0), Vector2(0.22, 0.04), Vector2(0.3, 0.14), Vector2(0.28, 0.26), Vector2(0.16, 0.34), Vector2(0.03, 0.33)]
	for i in prof.size():
		prof[i] = prof[i] * s
	k.add_lathe(MeshKit.xf_at(p, rng.randf() * TAU), prof, 20, Color(0.95, 0.55, 0.18), func(t: float, y: float, a: float) -> Color:
		var rib := 0.5 + 0.5 * cos(a * 10.0)
		return Color(0.95, 0.55, 0.18).darkened(0.18 * (1.0 - rib)), true, false)
	k.add_stick(p + Vector3(0, 0.32 * s, 0), p + Vector3(0.03, 0.42 * s, 0.02), 0.025 * s, 0.018 * s, Color(0.45, 0.4, 0.22), 5)
	for i in 3:
		var a := rng.randf() * TAU
		plants.add_blob(MeshKit.xf_at(p + Vector3(cos(a) * 0.4, 0.03, sin(a) * 0.4) * s, a), Vector3(0.18, 0.03, 0.15) * s, Color(0.36, 0.58, 0.26, 0.5), 1, 0.25, i)
	plants.add_stick(p + Vector3(0, 0.05, 0), p + Vector3(rng.randf_range(-0.6, 0.6), 0.02, rng.randf_range(-0.6, 0.6)), 0.015, 0.01, Color(0.38, 0.56, 0.25, 0.3), 4)


static func _scarecrow(k: MeshKit, cloth: MeshKit, p: Vector3, rng: RandomNumberGenerator) -> void:
	k.add_box(MeshKit.xf_at(p + Vector3(0, 0.9, 0)), Vector3(0.09, 1.8, 0.09), U.WOOD, 0.02)
	k.add_box(MeshKit.xf_at(p + Vector3(0, 1.35, 0)), Vector3(1.3, 0.08, 0.08), U.WOOD, 0.02)
	# straw-stuffed shirt and sack head
	cloth.add_blob(MeshKit.xf_at(p + Vector3(0, 1.2, 0)), Vector3(0.28, 0.34, 0.2), Color(0.45, 0.58, 0.78, 0.6), 2, 0.12, 4)
	for sx in [-1.0, 1.0]:
		cloth.add_blob(MeshKit.xf_at(p + Vector3(sx * 0.4, 1.32, 0)), Vector3(0.22, 0.09, 0.09), Color(0.45, 0.58, 0.78, 0.8), 1, 0.1, 5)
		for i in 4:
			cloth.add_stick(p + Vector3(sx * 0.6, 1.32, 0), p + Vector3(sx * (0.68 + rng.randf() * 0.08), 1.25 - rng.randf() * 0.12, rng.randf_range(-0.05, 0.05)), 0.01, 0.005, Color(0.95, 0.82, 0.5, 1.0), 3)
	k.add_blob(MeshKit.xf_at(p + Vector3(0, 1.66, 0)), Vector3(0.17, 0.19, 0.16), Color(0.85, 0.75, 0.55), 2, 0.1, 9)
	k.add_blob(MeshKit.xf_at(p + Vector3(-0.06, 1.7, 0.145)), Vector3(0.025, 0.025, 0.01), Color(0.2, 0.18, 0.18), 1, 0.0)
	k.add_blob(MeshKit.xf_at(p + Vector3(0.06, 1.7, 0.145)), Vector3(0.025, 0.025, 0.01), Color(0.2, 0.18, 0.18), 1, 0.0)
	k.add_box(MeshKit.xf_at(p + Vector3(0, 1.6, 0.15), 0.0, Vector3.ONE, Vector3(0, 0, 0.1)), Vector3(0.1, 0.012, 0.01), Color(0.55, 0.25, 0.2), 0.0)
	# floppy hat
	k.add_lathe(MeshKit.xf_at(p + Vector3(0, 1.78, 0), 0.0, Vector3.ONE, Vector3(0.1, 0, -0.08)), [Vector2(0.32, 0), Vector2(0.3, 0.03), Vector2(0.15, 0.05), Vector2(0.14, 0.2), Vector2(0.0, 0.22)], 14, Color(0.6, 0.45, 0.3), Callable(), true, false)
	k.add_torus(MeshKit.xf_at(p + Vector3(0, 1.84, 0), 0.0, Vector3.ONE, Vector3(0.1, 0, -0.08)), 0.15, 0.025, Color(0.85, 0.35, 0.3), 14, 4)
	# a crow friend perched on the arm
	var cp := p + Vector3(0.5, 1.42, 0)
	k.add_blob(MeshKit.xf_at(cp), Vector3(0.08, 0.07, 0.12), Color(0.15, 0.15, 0.2), 1, 0.1)
	k.add_blob(MeshKit.xf_at(cp + Vector3(0, 0.07, 0.08)), Vector3(0.05, 0.05, 0.05), Color(0.15, 0.15, 0.2), 1, 0.0)
	k.add_lathe(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), cp + Vector3(0, 0.07, 0.12)), [Vector2(0.015, 0), Vector2(0.0, 0.05)], 5, Color(0.9, 0.7, 0.25))
