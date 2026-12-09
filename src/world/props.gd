class_name Props
extends RefCounted
## Fences, tools, signpost, washing line, wheelbarrow, mailbox and other
## small details that make the homestead feel lived in.

const L := preload("res://src/world/layout.gd")
const U := preload("res://src/world/build_util.gd")


## Picket fence from a to b (x, z); skips a 1.6 m opening centred on `gap`.
static func fence_line(k: MeshKit, body: StaticBody3D, a: Vector2, b: Vector2, rng: RandomNumberGenerator, gap := Vector2.INF, height := 0.75, picket := true) -> void:
	var dir := (b - a)
	var length := dir.length()
	dir /= length
	var yaw := -atan2(dir.y, dir.x)
	var col := Color(0.95, 0.93, 0.86) if picket else U.WOOD
	var posts := int(ceil(length / 1.2))
	var gap_t := -1.0
	if gap != Vector2.INF:
		gap_t = (gap - a).dot(dir)
	var gap_half := 0.85
	var seg_start := 0.0
	for i in posts + 1:
		var t := length * float(i) / posts
		if gap_t >= 0.0 and absf(t - gap_t) < gap_half:
			continue
		var p2 := a + dir * t
		var y := L.height_at(p2.x, p2.y)
		k.add_box(MeshKit.xf_at(Vector3(p2.x, y + height * 0.5, p2.y), yaw + rng.randf_range(-0.05, 0.05), Vector3.ONE, Vector3(rng.randf_range(-0.03, 0.03), 0, 0)), Vector3(0.11, height + 0.1, 0.11), col.darkened(0.05) if picket else U.WOOD_DARK, 0.03)
	# rails + pickets in each continuous run
	var runs := []
	if gap_t >= 0.0:
		runs = [[0.0, gap_t - gap_half], [gap_t + gap_half, length]]
		# gate posts
		for gt: float in [gap_t - gap_half, gap_t + gap_half]:
			var gp := a + dir * gt
			var gy := L.height_at(gp.x, gp.y)
			k.add_box(MeshKit.xf_at(Vector3(gp.x, gy + height * 0.6, gp.y), yaw), Vector3(0.14, height * 1.2, 0.14), col.darkened(0.08), 0.03)
			k.add_blob(MeshKit.xf_at(Vector3(gp.x, gy + height * 1.22, gp.y)), Vector3(0.08, 0.06, 0.08), col, 1, 0.0)
		# an open gate leaf
		var hinge := a + dir * (gap_t + gap_half)
		var gy2 := L.height_at(hinge.x, hinge.y)
		var leaf_dir := dir.rotated(-1.9)
		for r in [0.25, 0.6]:
			var s1 := hinge
			var s2 := hinge + leaf_dir * 1.4
			k.add_box(MeshKit.xf_at(Vector3((s1.x + s2.x) * 0.5, gy2 + r, (s1.y + s2.y) * 0.5), -atan2(leaf_dir.y, leaf_dir.x)), Vector3(1.4, 0.07, 0.04), col, 0.015)
		for i in 7:
			var q := hinge + leaf_dir * (0.1 + i * 0.2)
			k.add_box(MeshKit.xf_at(Vector3(q.x, gy2 + 0.42, q.y), -atan2(leaf_dir.y, leaf_dir.x)), Vector3(0.07, 0.62, 0.03), col, 0.03)
	else:
		runs = [[0.0, length]]
	for run in runs:
		var t0: float = run[0]
		var t1: float = run[1]
		if t1 - t0 < 0.1:
			continue
		var p0 := a + dir * t0
		var p1 := a + dir * t1
		var mid := (p0 + p1) * 0.5
		var ym := L.height_at(mid.x, mid.y)
		for rh in [0.25, 0.58]:
			k.add_box(MeshKit.xf_at(Vector3(mid.x, ym + rh * height / 0.75, mid.y), yaw), Vector3(t1 - t0, 0.06, 0.04), col, 0.015)
		if body:
			BuildUtil.box_collider(body, MeshKit.xf_at(Vector3(mid.x, ym + height * 0.5, mid.y), yaw), Vector3(t1 - t0, height, 0.18))
		if picket:
			var n := int((t1 - t0) / 0.19)
			for i in n:
				var q := a + dir * (t0 + (i + 0.5) * (t1 - t0) / n)
				var y := L.height_at(q.x, q.y)
				var ph := height * rng.randf_range(0.88, 1.0)
				k.add_box(MeshKit.xf_at(Vector3(q.x, y + ph * 0.5, q.y) + Vector3(-dir.y, 0, dir.x) * 0.03, yaw, Vector3.ONE, Vector3(0, 0, rng.randf_range(-0.04, 0.04))), Vector3(0.085, ph, 0.025), col, 0.035)


static func rake(k: MeshKit, base: Vector3, yaw: float) -> void:
	var xf := MeshKit.xf_at(base + Vector3(0, L.height_at(base.x, base.z), 0), yaw, Vector3.ONE, Vector3(0.25, 0, 0))
	k.add_stick(xf * Vector3(0, 0.0, 0), xf * Vector3(0, 1.4, 0), 0.02, 0.018, U.WOOD_LIGHT, 5)
	k.add_box(xf * MeshKit.xf_at(Vector3(0, 0.05, 0)), Vector3(0.35, 0.04, 0.04), U.IRON, 0.01)
	for i in 7:
		k.add_box(xf * MeshKit.xf_at(Vector3(-0.15 + i * 0.05, 0.0, 0.02)), Vector3(0.012, 0.08, 0.012), U.IRON, 0.0)


static func shovel(k: MeshKit, base: Vector3, yaw: float) -> void:
	var xf := MeshKit.xf_at(base + Vector3(0, L.height_at(base.x, base.z), 0), yaw, Vector3.ONE, Vector3(0.2, 0, 0.1))
	k.add_stick(xf * Vector3(0, 0.25, 0), xf * Vector3(0, 1.2, 0), 0.02, 0.018, U.WOOD_LIGHT, 5)
	k.add_box(xf * MeshKit.xf_at(Vector3(0, 1.22, 0)), Vector3(0.16, 0.04, 0.04), U.WOOD_LIGHT, 0.015)
	k.add_box(xf * MeshKit.xf_at(Vector3(0, 0.12, 0)), Vector3(0.2, 0.26, 0.02), Color(0.6, 0.6, 0.62), 0.03)


static func build(parent: Node3D, fader: OcclusionFader) -> Node3D:
	var root := Node3D.new()
	root.name = "Props"
	parent.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9090
	var k := MeshKit.new()
	var cloth := MeshKit.new()
	var body := U.static_body(root)
	# rustic split-rail fence along stretches of the island edge
	var edge_runs := [[-2.75, -2.2], [-1.3, -0.65], [0.35, 0.9], [1.95, 2.45], [2.6, 2.9]]
	for run in edge_runs:
		var a0: float = run[0]
		var a1: float = run[1]
		var steps := int((a1 - a0) / 0.09) + 1
		for i in steps:
			var t0 := lerpf(a0, a1, float(i) / steps)
			var t1 := lerpf(a0, a1, float(i + 1) / steps)
			var r0 := L.edge_radius(t0) - 1.0
			var r1 := L.edge_radius(t1) - 1.0
			var pa := Vector2(cos(t0), sin(t0)) * r0
			var pb := Vector2(cos(t1), sin(t1)) * r1
			if not L.is_free(pa.x, pa.y, -0.6) or L.path_distance(pa.x, pa.y) < 0.3:
				continue
			fence_line(k, null, pa, pb, rng, Vector2.INF, 0.7, false)
	# signpost on the plaza pointing to each station
	_signpost(k, Vector3(-1.3, 0, 4.6), rng)
	U.cylinder_collider(body, Vector3(-1.3, 0, 4.6), 0.12, 1.6)
	# washing line between the cottage and the apple tree
	var p0 := Vector3(-5.6, 0, -5.3)
	var p1 := Vector3(-3.4, 0, -7.6)
	for p in [p0, p1]:
		p.y = L.height_at(p.x, p.z)
		k.add_box(MeshKit.xf_at(p + Vector3(0, 0.9, 0)), Vector3(0.09, 1.8, 0.09), U.WOOD, 0.02)
		k.add_box(MeshKit.xf_at(p + Vector3(0, 1.72, 0), -atan2(p1.z - p0.z, p1.x - p0.x) + PI * 0.5), Vector3(0.4, 0.06, 0.06), U.WOOD, 0.01)
		U.cylinder_collider(body, p, 0.1, 1.8)
	var line_y := 1.72
	var prev := p0 + Vector3(0, line_y, 0)
	for i in range(1, 11):
		var t := float(i) / 10.0
		var q := p0.lerp(p1, t) + Vector3(0, line_y - sin(t * PI) * 0.12, 0)
		k.add_stick(prev, q, 0.006, 0.006, Color(0.9, 0.88, 0.82), 3)
		prev = q
	var laundry := [Color(0.95, 0.75, 0.75), Color(0.75, 0.85, 0.95), Color(0.98, 0.96, 0.9), Color(0.9, 0.85, 0.55)]
	for i in 4:
		var t := 0.18 + i * 0.21
		var q := p0.lerp(p1, t) + Vector3(0, line_y - sin(t * PI) * 0.12, 0)
		var lyaw := -atan2(p1.z - p0.z, p1.x - p0.x)
		var w := 0.35 if i != 2 else 0.5
		var h := 0.45 if i != 1 else 0.35
		# cloth: a subdivided panel whose sway weight grows downward
		var cols := 4
		var rows := 4
		var base := cloth.verts.size()
		var bxf := Transform3D(Basis(Vector3.UP, lyaw), q)
		for r in rows + 1:
			for c in cols + 1:
				var lp := Vector3(-w * 0.5 + w * c / cols, -h * r / rows, 0)
				var col: Color = laundry[i]
				if i == 3 and r % 2 == 0:
					col = col.darkened(0.15)
				col.a = float(r) / rows
				cloth._add_vertex(bxf * lp, bxf.basis * Vector3(0, 0, 1), col)
		for r in rows:
			for c in cols:
				var a := base + r * (cols + 1) + c
				var b := a + cols + 1
				cloth.indices.append_array([a, a + 1, b, a + 1, b + 1, b])
		k.add_box(MeshKit.xf_at(q + Vector3(-0.1, 0.0, 0), lyaw), Vector3(0.025, 0.07, 0.025), U.WOOD_LIGHT, 0.0)
		k.add_box(MeshKit.xf_at(q + Vector3(0.1, 0.0, 0), lyaw), Vector3(0.025, 0.07, 0.025), U.WOOD_LIGHT, 0.0)
	# wheelbarrow full of soil near the garden gate
	_wheelbarrow(k, MeshKit.xf_at(Vector3(-5.3, L.height_at(-5.3, 6.4), 6.4), 0.9))
	U.cylinder_collider(body, Vector3(-5.3, 0, 6.4), 0.5, 0.7)
	# mailbox and a little entrance arch at the south path
	var mb := Vector3(1.4, 0, 11.8)
	mb.y = L.height_at(mb.x, mb.z)
	k.add_box(MeshKit.xf_at(mb + Vector3(0, 0.5, 0)), Vector3(0.08, 1.0, 0.08), U.WOOD, 0.02)
	k.add_box(MeshKit.xf_at(mb + Vector3(0, 1.06, 0)), Vector3(0.24, 0.2, 0.4), U.TEAL, 0.06)
	k.add_lathe(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), mb + Vector3(0, 1.15, -0.2)), [Vector2(0.12, 0), Vector2(0.12, 0.4)], 10, U.TEAL, Callable(), true, true)
	k.add_box(MeshKit.xf_at(mb + Vector3(0.14, 1.16, 0.05)), Vector3(0.02, 0.18, 0.04), Color(0.85, 0.25, 0.22), 0.0)
	U.cylinder_collider(body, mb, 0.15, 1.2)
	for sx in [-1.0, 1.0]:
		var ap := Vector3(sx * 1.05, 0, 12.0)
		ap.y = L.height_at(ap.x, ap.z)
		k.add_box(MeshKit.xf_at(ap + Vector3(0, 1.0, 0)), Vector3(0.14, 2.0, 0.14), U.WOOD, 0.03)
		U.cylinder_collider(body, ap, 0.12, 2.0)
	var arch_y := L.height_at(0, 12.0) + 2.05
	k.add_box(MeshKit.xf_at(Vector3(0, arch_y, 12.0)), Vector3(2.5, 0.16, 0.18), U.WOOD_DARK, 0.03)
	k.add_box(MeshKit.xf_at(Vector3(0, arch_y + 0.25, 12.02)), Vector3(1.3, 0.34, 0.06), U.WOOD_LIGHT, 0.03)
	for i in 9:
		cloth.add_blob(MeshKit.xf_at(Vector3(-1.1 + i * 0.27, arch_y + 0.1 + rng.randf() * 0.08, 12.0 + rng.randf_range(-0.1, 0.1))), Vector3(0.16, 0.12, 0.14), U.vary(Color(0.38, 0.6, 0.3, 0.5), rng), 1, 0.3, i)
		if i % 2 == 0:
			cloth.add_blob(MeshKit.xf_at(Vector3(-1.1 + i * 0.27, arch_y + 0.2, 12.1)), Vector3(0.06, 0.05, 0.06), Color(0.98, 0.6, 0.7, 0.6), 1, 0.2, i)
	# barrels and crates by the greenhouse, a stack of pots, birdhouse
	var g := L.GREENHOUSE
	U.crate(k, MeshKit.xf_at(Vector3(g.x + 3.3, 0, g.z + 1.4), 0.3), 0.5)
	U.crate(k, MeshKit.xf_at(Vector3(g.x + 3.3, 0.5, g.z + 1.4), 0.6), 0.45)
	U.box_collider(body, MeshKit.xf_at(Vector3(g.x + 3.3, 0.5, g.z + 1.4)), Vector3(0.6, 1.0, 0.6))
	for i in 4:
		U.pot(k, Vector3(g.x + 3.2 + (i % 2) * 0.35, 0.0, g.z - 0.3 + (i / 2) * 0.4), 0.24, U.TERRACOTTA)
	for i in 3:
		U.pot(k, Vector3(g.x - 3.2, i * 0.15, g.z + 1.5), 0.22, U.TERRACOTTA.darkened(0.05 * i))
	var bh := Vector3(-2.4, 0, -6.8)
	bh.y = L.height_at(bh.x, bh.z)
	k.add_box(MeshKit.xf_at(bh + Vector3(0, 0.9, 0)), Vector3(0.08, 1.8, 0.08), U.WOOD, 0.02)
	k.add_box(MeshKit.xf_at(bh + Vector3(0, 1.95, 0)), Vector3(0.3, 0.32, 0.28), Color(0.85, 0.65, 0.45), 0.03)
	for sz in [-1.0, 1.0]:
		k.add_box(MeshKit.xf_at(bh + Vector3(0, 2.17, sz * 0.1), 0.0, Vector3.ONE, Vector3(sz * 0.6, 0, 0)), Vector3(0.38, 0.03, 0.24), U.TERRACOTTA, 0.01)
	k.add_cylinder(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), bh + Vector3(0, 2.0, 0.13)), 0.05, 0.05, 0.02, 10, Color(0.15, 0.12, 0.1))
	U.cylinder_collider(body, bh, 0.1, 1.8)
	# hay bale seats by the plaza
	for hp: Vector3 in [Vector3(-3.9, 0, 0.9), Vector3(3.9, 0, -0.1), Vector3(3.4, 0, 3.0), Vector3(-4.4, 0, -3.3)]:
		if not L.is_free(hp.x, hp.z, 0.5):
			continue
		hp.y = L.height_at(hp.x, hp.z)
		k.add_box(MeshKit.xf_at(hp + Vector3(0, 0.25, 0), rng.randf() * TAU), Vector3(0.9, 0.5, 0.5), U.STRAW, 0.1)
		BuildUtil.box_collider(body, MeshKit.xf_at(hp + Vector3(0, 0.25, 0)), Vector3(0.9, 0.5, 0.9))
	var mi := U.mesh_node(root, k, Materials.world(), "PropsSolid")
	U.mesh_node(root, cloth, Materials.foliage_soft(), "Cloth")
	return root


static func _signpost(k: MeshKit, p: Vector3, rng: RandomNumberGenerator) -> void:
	p.y = L.height_at(p.x, p.z)
	k.add_box(MeshKit.xf_at(p + Vector3(0, 0.85, 0)), Vector3(0.1, 1.7, 0.1), U.WOOD_DARK, 0.02)
	k.add_blob(MeshKit.xf_at(p + Vector3(0, 1.72, 0)), Vector3(0.08, 0.05, 0.08), U.WOOD_DARK, 1, 0.0)
	var targets := [
		[L.GREENHOUSE, Color(0.95, 0.68, 0.32)], [L.NEST, Color(0.95, 0.85, 0.55)],
		[Vector3(12.1, 0, 3.0), Color(0.6, 0.82, 0.95)], [L.COTTAGE, Color(0.9, 0.6, 0.55)], [L.GARDEN, Color(0.6, 0.82, 0.5)]]
	for i in targets.size():
		var t: Vector3 = targets[i][0]
		var d := Vector2(t.x - p.x, t.z - p.z).normalized()
		var yaw := -atan2(d.y, d.x)
		var y := 1.5 - i * 0.2
		var c := p + Vector3(d.x, 0, d.y) * 0.32 + Vector3(0, y, 0)
		k.add_box(MeshKit.xf_at(c, yaw), Vector3(0.62, 0.15, 0.04), BuildUtil.WOOD_LIGHT, 0.02)
		k.add_lathe(Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, -PI * 0.5), c + Vector3(d.x, 0, d.y) * 0.31), [Vector2(0.075, 0), Vector2(0.0, 0.1)], 3, BuildUtil.WOOD_LIGHT)
		# painted colour band for the destination
		k.add_box(MeshKit.xf_at(c + Vector3(-d.y, 0, d.x) * 0.0 + Vector3(0, 0, 0), yaw), Vector3(0.18, 0.1, 0.05), targets[i][1], 0.02)


static func _wheelbarrow(k: MeshKit, xf: Transform3D) -> void:
	var tray := xf * MeshKit.xf_at(Vector3(0, 0.42, 0), 0.0, Vector3.ONE, Vector3(0, 0, 0.12))
	k.add_lathe(tray * Transform3D(Basis().scaled(Vector3(1.0, 1.0, 0.7)), Vector3(0, -0.15, 0)), [Vector2(0.22, 0), Vector2(0.42, 0.28)], 12, Color(0.45, 0.6, 0.55), Callable(), true, false)
	k.add_lathe(tray * Transform3D(Basis().scaled(Vector3(1.0, 1.0, 0.7)), Vector3(0, -0.15, 0)), [Vector2(0.405, 0.27), Vector2(0.21, 0.01)], 12, Color(0.36, 0.5, 0.46))
	k.add_blob(tray * MeshKit.xf_at(Vector3(0, 0.08, 0)), Vector3(0.34, 0.08, 0.22), BuildUtil.SOIL, 1, 0.2)
	k.add_lathe(xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.5, 0.17, -0.05)), [Vector2(0.17, 0), Vector2(0.17, 0.1)], 14, BuildUtil.IRON, Callable(), true, true)
	for sz in [-1.0, 1.0]:
		k.add_stick(xf * Vector3(0.5, 0.18, sz * 0.08), xf * Vector3(-0.75, 0.55, sz * 0.22), 0.025, 0.022, BuildUtil.WOOD, 5)
		k.add_stick(xf * Vector3(-0.2, 0.35, sz * 0.18), xf * Vector3(-0.22, 0.0, sz * 0.2), 0.02, 0.02, BuildUtil.WOOD, 5)
