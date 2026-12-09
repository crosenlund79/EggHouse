class_name DioramaTerrain
extends Node3D
## The miniature island: grassy top, layered earth cliffs, rocky underside,
## worn paths with cobbles, terrain collision and the invisible safety rim.

const L := preload("res://src/world/layout.gd")
const SEGMENTS := 240
const RINGS := 52

var _noise := FastNoiseLite.new()


func build() -> void:
	_noise.seed = 11
	_noise.frequency = 0.12
	_build_top()
	_build_sides()
	_build_paths()
	_build_boundary()


func _grass_color(x: float, z: float) -> Color:
	var n := _noise.get_noise_2d(x, z) * 0.5 + 0.5
	var n2 := _noise.get_noise_2d(x * 3.1 + 40.0, z * 3.1) * 0.5 + 0.5
	var a := Color(0.36, 0.56, 0.22)
	var b := Color(0.52, 0.68, 0.27)
	var c := a.lerp(b, n)
	c = c.lerp(Color(0.62, 0.70, 0.30), smoothstep(0.65, 0.9, n2) * 0.5)
	# worn, sun-dried grass close to the paths
	var pd := L.path_distance(x, z)
	if pd < 1.2:
		c = c.lerp(Color(0.62, 0.62, 0.34), (1.0 - clampf(pd / 1.2, 0.0, 1.0)) * 0.45)
	# darker, lusher near the edge lip
	var m := L.inside_margin(x, z)
	if m < 1.0:
		c = c.lerp(Color(0.30, 0.48, 0.20), (1.0 - m) * 0.5)
	return c


func _build_top() -> void:
	var kit := MeshKit.new()
	kit.jitter = 0.02
	var center_h := L.height_at(0, 0)
	var center := kit._add_vertex(Vector3(0, center_h, 0), Vector3.UP, _grass_color(0, 0))
	var ring_start := []
	for i in range(1, RINGS + 1):
		var t := float(i) / RINGS
		ring_start.append(kit.verts.size())
		for s in SEGMENTS:
			var ang := TAU * float(s) / SEGMENTS
			var r := L.edge_radius(ang) * t
			var x := cos(ang) * r
			var z := sin(ang) * r
			var h := L.height_at(x, z)
			kit._add_vertex(Vector3(x, h, z), Vector3.UP, _grass_color(x, z))
	# fan
	var r0: int = ring_start[0]
	for s in SEGMENTS:
		kit.indices.append_array([center, r0 + s, r0 + (s + 1) % SEGMENTS])
	for i in RINGS - 1:
		var a0: int = ring_start[i]
		var b0: int = ring_start[i + 1]
		for s in SEGMENTS:
			var s1 := (s + 1) % SEGMENTS
			kit.indices.append_array([a0 + s, b0 + s, a0 + s1, a0 + s1, b0 + s, b0 + s1])
	_recompute_normals(kit)
	var mi := MeshInstance3D.new()
	mi.name = "TerrainTop"
	mi.mesh = kit.commit(Materials.world())
	add_child(mi)
	# collision
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	body.collision_layer = 1
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(kit.faces())
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


static func _recompute_normals(kit: MeshKit) -> void:
	var acc := PackedVector3Array()
	acc.resize(kit.verts.size())
	for t in range(0, kit.indices.size(), 3):
		var ia := kit.indices[t]
		var ib := kit.indices[t + 1]
		var ic := kit.indices[t + 2]
		var n := (kit.verts[ic] - kit.verts[ia]).cross(kit.verts[ib] - kit.verts[ia])
		acc[ia] += n
		acc[ib] += n
		acc[ic] += n
	for i in acc.size():
		kit.normals[i] = acc[i].normalized() if acc[i].length() > 0.0 else Vector3.UP


func _earth_color(depth: float, wobble: float) -> Color:
	var d := depth + wobble
	if d < 0.16:
		return Color(0.38, 0.55, 0.22)       # grass lip
	if d < 0.5:
		return Color(0.30, 0.20, 0.13)       # dark topsoil
	if d < 1.25:
		return Color(0.47, 0.31, 0.19)       # loam
	if d < 1.45:
		return Color(0.40, 0.26, 0.16)       # thin dark seam
	if d < 2.3:
		return Color(0.66, 0.46, 0.28)       # sandy clay
	if d < 3.1:
		return Color(0.55, 0.50, 0.46)       # stone layer
	return Color(0.42, 0.39, 0.38)           # bedrock


func _build_sides() -> void:
	var kit := MeshKit.new()
	kit.jitter = 0.03
	var n3 := FastNoiseLite.new()
	n3.seed = 21
	n3.frequency = 0.35
	# rows: (depth below the edge, radius factor, outward offset)
	var rows := [
		[0.0, 1.0, 0.0], [0.06, 1.0, 0.07], [0.15, 1.0, 0.05], [0.2, 1.0, 0.0],
		[0.35, 1.0, -0.02], [0.5, 1.0, 0.0], [0.7, 1.0, 0.02], [0.9, 1.0, 0.0],
		[1.1, 1.0, -0.03], [1.25, 1.0, 0.0], [1.35, 1.0, -0.02], [1.45, 1.0, 0.0],
		[1.6, 1.0, 0.02], [1.9, 1.0, 0.0], [2.15, 1.0, 0.03], [2.3, 1.0, 0.0],
		[2.5, 0.99, 0.04], [2.8, 0.98, 0.0], [3.05, 0.97, 0.05], [3.2, 0.95, 0.0],
		[3.6, 0.88, 0.0], [4.1, 0.74, 0.0], [4.6, 0.55, 0.0], [5.0, 0.33, 0.0], [5.3, 0.12, 0.0]]
	var base := kit.verts.size()
	for s in SEGMENTS + 1:
		var ang := TAU * float(s % SEGMENTS) / SEGMENTS
		var dir := Vector3(cos(ang), 0, sin(ang))
		var er := L.edge_radius(ang)
		var top_h := L.height_at(dir.x * er, dir.z * er)
		var wob := n3.get_noise_2d(float(s) * 0.6, 0.0) * 0.08
		for row in rows:
			var depth: float = row[0]
			var rf: float = row[1]
			var out: float = row[2]
			var y := top_h - depth
			var rough := n3.get_noise_3d(dir.x * 6.0, y * 1.5, dir.z * 6.0) * (0.0 if depth < 0.2 else 0.16)
			var p := dir * (er * rf + out + rough) + Vector3(0, y, 0)
			kit._add_vertex(p, dir, kit._jit(_earth_color(depth, wob + n3.get_noise_2d(float(s), depth * 4.0) * 0.06), p))
	var nr := rows.size()
	for s in SEGMENTS:
		for r in nr - 1:
			var a := base + s * nr + r
			var b := a + nr
			kit.indices.append_array([a, a + 1, b, a + 1, b + 1, b])
	# bottom cap
	var bottom := kit._add_vertex(Vector3(0, -5.45, 0), Vector3.DOWN, Color(0.36, 0.33, 0.32))
	for s in SEGMENTS:
		var a := base + s * nr + nr - 1
		var b := base + (s + 1) * nr + nr - 1
		kit.indices.append_array([a, bottom, b])
	_recompute_normals(kit)
	var mi := MeshInstance3D.new()
	mi.name = "TerrainSides"
	mi.mesh = kit.commit(Materials.world())
	add_child(mi)
	# a few rocks poking out of the cliff, and hanging roots
	var rk := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 34:
		var ang := rng.randf() * TAU
		var er := L.edge_radius(ang)
		var depth := rng.randf_range(0.6, 2.3)
		var dir := Vector3(cos(ang), 0, sin(ang))
		var sz := rng.randf_range(0.25, 0.6)
		var rf := 1.0
		var p := dir * (er * rf + 0.05) + Vector3(0, L.height_at(dir.x * er, dir.z * er) - depth, 0)
		var g := rng.randf_range(0.5, 0.62)
		rk.add_blob(MeshKit.xf_at(p, rng.randf() * TAU), Vector3(sz, sz * 0.7, sz), Color(g, g * 0.96, g * 0.92), 1, 0.25, i)
	for i in 26:
		var ang := rng.randf() * TAU
		var er := L.edge_radius(ang)
		var dir := Vector3(cos(ang), 0, sin(ang))
		var top := dir * (er + 0.02) + Vector3(0, L.height_at(dir.x * er, dir.z * er) - 0.25, 0)
		var tip := top + dir * rng.randf_range(0.05, 0.2) + Vector3(0, -rng.randf_range(0.3, 0.8), 0)
		rk.add_stick(top, tip, 0.025, 0.008, Color(0.45, 0.32, 0.2), 4)
	var rmi := MeshInstance3D.new()
	rmi.mesh = rk.commit(Materials.world())
	add_child(rmi)


func _build_paths() -> void:
	var kit := MeshKit.new()
	kit.jitter = 0.03
	var dirt := Color(0.72, 0.60, 0.42)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var cob := MeshKit.new()
	cob.jitter = 0.05
	for ps in L.path_samples():
		var pts: PackedVector2Array = ps["pts"]
		var hw: float = ps["w"] * 0.5
		var base := kit.verts.size()
		var cols := 7
		for i in pts.size():
			var a := pts[max(i - 1, 0)]
			var b := pts[min(i + 1, pts.size() - 1)]
			var tng := (b - a).normalized()
			var nrm := Vector2(-tng.y, tng.x)
			for c in cols:
				var u := float(c) / (cols - 1) * 2.0 - 1.0
				var edge_wob := _noise.get_noise_2d(pts[i].x * 4.0, pts[i].y * 4.0 + u * 10.0) * 0.18
				var off := u * (hw + edge_wob * absf(u))
				var q := pts[i] + nrm * off
				var y := L.height_at(q.x, q.y) + 0.025 - absf(u) * 0.012
				var col := dirt.lerp(Color(0.60, 0.50, 0.34), absf(u) * 0.5 + _noise.get_noise_2d(q.x * 5.0, q.y * 5.0) * 0.3)
				kit._add_vertex(Vector3(q.x, y, q.y), Vector3.UP, col)
		for i in pts.size() - 1:
			for c in cols - 1:
				var a := base + i * cols + c
				var b := a + cols
				kit.indices.append_array([a, b, a + 1, a + 1, b, b + 1])
		# cobbles and pebbles scattered along the path
		for i in range(0, pts.size(), 2):
			for k in 2:
				var a2 := pts[max(i - 1, 0)]
				var b2 := pts[min(i + 1, pts.size() - 1)]
				var tng2 := (b2 - a2).normalized()
				var nrm2 := Vector2(-tng2.y, tng2.x)
				var q := pts[i] + nrm2 * rng.randf_range(-hw * 0.95, hw * 0.95) + tng2 * rng.randf_range(-0.2, 0.2)
				if rng.randf() < 0.45:
					continue
				var sz := rng.randf_range(0.1, 0.22)
				var g := rng.randf_range(0.76, 0.88)
				cob.add_blob(MeshKit.xf_at(Vector3(q.x, L.height_at(q.x, q.y) + 0.0, q.y), rng.randf() * TAU), Vector3(sz, sz * 0.22, sz * 0.8), Color(g, g * 0.9, g * 0.78), 1, 0.2, i * 7 + k, 0.0, 0.6)
	# plaza: ring of flagstones
	var pc := Vector2(L.PLAZA.x, L.PLAZA.z)
	var base2 := kit.verts.size()
	var segs := 40
	var rings := 6
	kit._add_vertex(Vector3(pc.x, 0.03, pc.y), Vector3.UP, dirt)
	for r in range(1, rings + 1):
		for s in segs:
			var ang := TAU * s / segs
			var rad := L.PLAZA_RADIUS * float(r) / rings + (_noise.get_noise_2d(ang * 4.0, 0.0) * 0.2 if r == rings else 0.0)
			var q := pc + Vector2(cos(ang), sin(ang)) * rad
			kit._add_vertex(Vector3(q.x, L.height_at(q.x, q.y) + 0.03 - (0.01 if r == rings else 0.0), q.y), Vector3.UP, dirt.lerp(Color(0.63, 0.52, 0.37), float(r) / rings * 0.4))
	for s in segs:
		kit.indices.append_array([base2, base2 + 1 + s, base2 + 1 + (s + 1) % segs])
	for r in rings - 1:
		for s in segs:
			var a := base2 + 1 + r * segs + s
			var a1 := base2 + 1 + r * segs + (s + 1) % segs
			var b := a + segs
			var b1 := a1 + segs
			kit.indices.append_array([a, b, a1, a1, b, b1])
	# flagstones in the plaza
	for r in 3:
		var count := 6 + r * 7
		for s in count:
			var ang := TAU * (s + r * 0.5) / count + rng.randf_range(-0.05, 0.05)
			var rad := 0.55 + r * 0.85
			var q := pc + Vector2(cos(ang), sin(ang)) * rad
			var g := rng.randf_range(0.8, 0.9)
			cob.add_box(MeshKit.xf_at(Vector3(q.x, 0.035, q.y), -ang + rng.randf_range(-0.1, 0.1)), Vector3(0.62, 0.05, 0.5 + r * 0.06), Color(g, g * 0.88, g * 0.74), 0.03)
	var mi := MeshInstance3D.new()
	mi.name = "Paths"
	mi.mesh = kit.commit(Materials.world())
	add_child(mi)
	var cmi := MeshInstance3D.new()
	cmi.name = "Cobbles"
	cmi.mesh = cob.commit(Materials.world())
	add_child(cmi)


func _build_boundary() -> void:
	## Invisible wall just inside the island edge, so neither the egg nor the
	## gardener can ever leave the diorama.
	var faces := PackedVector3Array()
	var inset := 0.7
	for s in SEGMENTS:
		var a0 := TAU * float(s) / SEGMENTS
		var a1 := TAU * float(s + 1) / SEGMENTS
		var p0 := Vector3(cos(a0), 0, sin(a0)) * (L.edge_radius(a0) - inset)
		var p1 := Vector3(cos(a1), 0, sin(a1)) * (L.edge_radius(a1) - inset)
		var lo := Vector3(0, -2.0, 0)
		var hi := Vector3(0, 4.0, 0)
		faces.append_array([p0 + lo, p1 + lo, p1 + hi, p0 + lo, p1 + hi, p0 + hi])
	var body := StaticBody3D.new()
	body.name = "SafetyRim"
	body.collision_layer = 16
	body.collision_mask = 0
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
