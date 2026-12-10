class_name DestinationWorld
extends Node3D
## One loaded expedition destination: a handcrafted floating island built
## procedurally (deterministically from its id, so host and guest build the
## same place), plus the shared building blocks the four destination
## builders use: ground, cliffs, grass, trees, bushes, rocks, giant
## mushrooms, crystals, ponds, bridges, lanterns, cottages and stalls.
## Only the active destination exists; it is freed on the way home.
##
## The builders also mark where things may appear on a visit:
##   spots      discovery spots {"pos", "sid" (handcrafted id or ""), "item", "hide"}
##   npc_spots  npc id -> {"pos", "yaw"}
##   wild_spots wander centres for wildlife

const U := preload("res://src/world/build_util.gd")

var dest := "woods"
var terrain: DestTerrain
var fader: OcclusionFader
var resolver: AssetResolver
var rng := RandomNumberGenerator.new()
var landing := Vector3(0, 0, 9.0)
var spots: Array = []
var npc_spots := {}
var wild_spots: Array = []
var low := false
var lights := 0
var props_root: Node3D
var body: StaticBody3D
## Shared mesh batches the builders add to (committed at the end).
var k_world := MeshKit.new()
var k_foliage := MeshKit.new()
var k_glow := MeshKit.new()
var _grass_mat: ShaderMaterial


func build(dest_id: String, fade: OcclusionFader, res: AssetResolver) -> void:
	dest = dest_id
	name = "Destination_" + dest
	fader = fade
	resolver = res
	low = GameSettings.is_low()
	var info := Destinations.info(dest)
	rng.seed = hash(dest) + 17
	terrain = DestTerrain.new()
	terrain.setup(info["terrain"])
	props_root = Node3D.new()
	props_root.name = "Props"
	add_child(props_root)
	body = U.static_body(self, "PropBodies")
	match dest:
		"woods":
			DestWoods.layout(self)
		"hollow":
			DestHollow.layout(self)
		"caverns":
			DestCaverns.layout(self)
		"village":
			DestVillage.layout(self)
	terrain.reserve(landing.x, landing.z, 2.6)
	terrain.flats.append(Vector3(landing.x, landing.z, 2.2))
	terrain.finalize()
	_build_ground(info["terrain"])
	match dest:
		"woods":
			DestWoods.decorate(self)
		"hollow":
			DestHollow.decorate(self)
		"caverns":
			DestCaverns.decorate(self)
		"village":
			DestVillage.decorate(self)
	_landing_pad()
	_commit_batches()


func ground(x: float, z: float) -> Vector3:
	return Vector3(x, terrain.height_at(x, z), z)


func _commit_batches() -> void:
	if not k_world.is_empty():
		U.mesh_node(props_root, k_world, Materials.world(), "Props")
	if not k_foliage.is_empty():
		U.mesh_node(props_root, k_foliage, Materials.foliage(), "Foliage")
	if not k_glow.is_empty():
		var gm := U.mesh_node(props_root, k_glow, Materials.emissive(), "Glow", false)
		gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- ground ----------------------------------------------------------------------------
func _build_ground(t: Dictionary) -> void:
	var grass: Array = t.get("grass", [Color(0.3, 0.5, 0.2), Color(0.45, 0.6, 0.25)])
	var path_col: Color = t.get("path", Color(0.55, 0.45, 0.32))
	var earth: Color = t.get("earth", Color(0.45, 0.3, 0.2))
	var noise := FastNoiseLite.new()
	noise.seed = int(t.get("seed", 1)) + 3
	noise.frequency = 0.12
	var col_fn := func(x: float, z: float) -> Color:
		var nn := noise.get_noise_2d(x, z) * 0.5 + 0.5
		var c: Color = (grass[0] as Color).lerp(grass[1], nn)
		var pd := terrain.path_distance(x, z)
		if pd < 0.3:
			c = c.lerp(path_col, clampf((0.3 - pd) / 0.6, 0.0, 1.0) * 0.9)
		var m := terrain.inside_margin(x, z)
		if m < 1.0:
			c = c.darkened((1.0 - m) * 0.2)
		var pi := terrain.pond_at(x, z)
		if pi >= 0:
			c = c.lerp(earth.darkened(0.2), 0.7)
		return c
	var segs := 150 if not low else 110
	var rings := 40 if not low else 30
	var kit := MeshKit.new()
	kit.jitter = 0.02
	var center := kit._add_vertex(Vector3(0, terrain.height_at(0, 0), 0), Vector3.UP, col_fn.call(0.0, 0.0))
	var starts := []
	for i in range(1, rings + 1):
		var tt := float(i) / rings
		starts.append(kit.verts.size())
		for s in segs:
			var ang := TAU * float(s) / segs
			var r := terrain.edge_radius(ang) * tt
			var x := cos(ang) * r
			var z := sin(ang) * r
			kit._add_vertex(Vector3(x, terrain.height_at(x, z), z), Vector3.UP, col_fn.call(x, z))
	var r0: int = starts[0]
	for s in segs:
		kit.indices.append_array([center, r0 + s, r0 + (s + 1) % segs])
	for i in rings - 1:
		var a0: int = starts[i]
		var b0: int = starts[i + 1]
		for s in segs:
			var s1 := (s + 1) % segs
			kit.indices.append_array([a0 + s, b0 + s, a0 + s1, a0 + s1, b0 + s, b0 + s1])
	DioramaTerrain._recompute_normals(kit)
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = kit.commit(Materials.world())
	add_child(mi)
	var gb := StaticBody3D.new()
	gb.name = "GroundBody"
	gb.collision_layer = 1
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(kit.faces())
	var cs := CollisionShape3D.new()
	cs.shape = shape
	gb.add_child(cs)
	add_child(gb)
	# cliffs: layered earth under the rim
	var sk := MeshKit.new()
	sk.jitter = 0.03
	var depths := [0.0, 0.12, 0.3, 0.6, 1.0, 1.4, 1.9, 2.4, 2.9, 3.5, 4.1, 4.6, 5.0]
	var radius_f := [1.0, 1.0, 1.0, 1.0, 1.0, 0.99, 0.98, 0.96, 0.92, 0.82, 0.62, 0.38, 0.12]
	var n3 := FastNoiseLite.new()
	n3.seed = int(t.get("seed", 1)) + 11
	n3.frequency = 0.35
	var base := sk.verts.size()
	for s in segs + 1:
		var ang := TAU * float(s % segs) / segs
		var dir := Vector3(cos(ang), 0, sin(ang))
		var er := terrain.edge_radius(ang)
		var top_h := terrain.height_at(dir.x * er, dir.z * er)
		for ri in depths.size():
			var depth: float = depths[ri]
			var y := top_h - depth
			var rough := n3.get_noise_3d(dir.x * 6.0, y * 1.5, dir.z * 6.0) * (0.0 if depth < 0.2 else 0.18)
			var p := dir * (er * float(radius_f[ri]) + rough) + Vector3(0, y, 0)
			var c := (grass[0] as Color) if depth < 0.1 else earth.lerp(earth.darkened(0.35), clampf(depth / 5.0, 0.0, 1.0))
			if int(depth * 2.0) % 2 == 1 and depth > 0.2:
				c = c.lightened(0.08)
			sk._add_vertex(p, dir, sk._jit(c, p))
	var nr := depths.size()
	for s in segs:
		for r in nr - 1:
			var ia := base + s * nr + r
			var ib := ia + nr
			sk.indices.append_array([ia, ia + 1, ib, ia + 1, ib + 1, ib])
	DioramaTerrain._recompute_normals(sk)
	var smi := MeshInstance3D.new()
	smi.name = "Cliffs"
	smi.mesh = sk.commit(Materials.world())
	add_child(smi)
	# hanging roots and rocks in the cliffs
	for i in 26:
		var ang := rng.randf() * TAU
		var er := terrain.edge_radius(ang)
		var dir := Vector3(cos(ang), 0, sin(ang))
		var top := dir * (er + 0.02) + Vector3(0, terrain.height_at(dir.x * er, dir.z * er) - 0.25, 0)
		k_world.add_stick(top, top + dir * rng.randf_range(0.05, 0.2) + Vector3(0, -rng.randf_range(0.3, 0.9), 0), 0.025, 0.008, earth.darkened(0.2), 4)
		var g := rng.randf_range(0.45, 0.6)
		var rp := dir * (er + 0.05) + Vector3(0, top.y - rng.randf_range(0.6, 2.4), 0)
		k_world.add_blob(MeshKit.xf_at(rp, rng.randf() * TAU), Vector3.ONE * rng.randf_range(0.25, 0.55), Color(g, g * 0.97, g * 0.95), 1, 0.25, i)


## Wind-swept grass tufts everywhere except paths, ponds and reserved spots.
func scatter_grass(count: int, root: Color, tip: Color, tint_a := Color(0.45, 0.5, 0.45), tint_b := Color(0.56, 0.52, 0.4)) -> void:
	if low:
		count = int(count * 0.45)
	_grass_mat = ShaderMaterial.new()
	_grass_mat.shader = load("res://shaders/grass.gdshader")
	_grass_mat.set_shader_parameter("root_color", root)
	_grass_mat.set_shader_parameter("tip_color", tip)
	var noise := FastNoiseLite.new()
	noise.seed = hash(dest) % 1000
	noise.frequency = 0.18
	var xforms: Array[Transform3D] = []
	var tints: Array[Color] = []
	var tries := 0
	while xforms.size() < count and tries < count * 4:
		tries += 1
		var x := rng.randf_range(-terrain.a, terrain.a)
		var z := rng.randf_range(-terrain.b, terrain.b)
		var m := terrain.inside_margin(x, z)
		if m < 0.15 or terrain.path_distance(x, z) < -0.05 or terrain.pond_at(x, z) >= 0:
			continue
		var blocked := false
		for f: Vector3 in terrain.flats:
			if Vector2(x - f.x, z - f.y).length() < f.z:
				blocked = true
		if blocked or rng.randf() > noise.get_noise_2d(x, z) * 0.4 + 0.65:
			continue
		var s := rng.randf_range(0.7, 1.35)
		xforms.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.25), s)), Vector3(x, terrain.height_at(x, z) - 0.01, z)))
		tints.append(tint_a.lerp(tint_b, noise.get_noise_2d(x * 2.3, z * 2.3) * 0.5 + 0.5))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = Vegetation._blade_cluster()
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_custom_data(i, tints[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Grass"
	mmi.multimesh = mm
	mmi.material_override = _grass_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


## Random free spot (or Vector3.INF after `tries` failures).
func free_spot(r: float, tries := 40, area := Rect2()) -> Vector3:
	for i in tries:
		var x := rng.randf_range(-terrain.a, terrain.a)
		var z := rng.randf_range(-terrain.b, terrain.b)
		if area.size != Vector2.ZERO:
			x = rng.randf_range(area.position.x, area.end.x)
			z = rng.randf_range(area.position.y, area.end.y)
		if terrain.is_free(x, z, r):
			return ground(x, z)
	return Vector3.INF


# --- building blocks --------------------------------------------------------------------
func tree(kind: String, x: float, z: float, s: float) -> void:
	var p := ground(x, z) - Vector3(0, 0.05, 0)
	Vegetation._tree(props_root, kind, p, s, rng, fader)
	U.cylinder_collider(body, p, 0.22 * s + 0.05, 2.0)
	terrain.reserve(x, z, 0.6 * s)


func bush(x: float, z: float, s: float, green: Color, flower := Color(0, 0, 0, 0)) -> void:
	var y := terrain.height_at(x, z)
	for b in 3:
		var o := Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35)) * s
		var r := s * rng.randf_range(0.45, 0.65)
		k_foliage.add_blob(MeshKit.xf_at(Vector3(x, y + r * 0.6, z) + o, rng.randf() * TAU), Vector3(r, r * 0.85, r), U.vary(green, rng, 0.05), 2, 0.25, rng.randi() % 999, 0.5, 0.3)
	if flower.a > 0.0:
		for f in 8:
			var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.1, 1.0), rng.randf_range(-1, 1)).normalized()
			k_foliage.add_blob(MeshKit.xf_at(Vector3(x, y + s * 0.5, z) + d * s * 0.6), Vector3(0.1, 0.08, 0.1), U.vary(flower, rng, 0.05), 1, 0.3, f, 0.5)
	terrain.reserve(x, z, s * 0.5)


func rock(x: float, z: float, s: float, col := Color(0.64, 0.62, 0.58), moss := Color(0.42, 0.58, 0.3), solid := true) -> void:
	var p := ground(x, z)
	k_world.add_blob(MeshKit.xf_at(p + Vector3(0, s * 0.25, 0), rng.randf() * TAU), Vector3(s, s * 0.7, s * 0.85), col, 1, 0.3, rng.randi() % 999, 0.0, 0.3, func(nrm: Vector3, _w: Vector3) -> Color:
		return moss if nrm.y > 0.55 else col)
	if solid and s > 0.45:
		U.sphere_collider(body, p + Vector3(0, s * 0.15, 0), s * 0.7)
	terrain.reserve(x, z, s * 0.8)


func log_pile(x: float, z: float, yaw: float, length := 2.2, r := 0.28) -> void:
	var p := ground(x, z) + Vector3(0, r * 0.9, 0)
	var d := Vector3(cos(yaw), 0, sin(yaw)) * length * 0.5
	k_world.add_stick(p - d, p + d, r, r * 0.92, Color(0.45, 0.32, 0.22), 9)
	for e in [-1.0, 1.0]:
		k_world.add_cylinder(Transform3D(MeshKit.basis_from_y(d.normalized() * e), p + d * e * 1.01), r * 0.9, r * 0.9, 0.02, 9, Color(0.78, 0.62, 0.42))
	k_foliage.add_blob(MeshKit.xf_at(p + Vector3(0, r * 0.8, 0)), Vector3(length * 0.35, r * 0.35, r * 0.8), Color(0.38, 0.55, 0.28), 1, 0.3, 4, 0.2, 0.5)
	U.box_collider(body, Transform3D(Basis(Vector3.UP, -yaw), p), Vector3(length, r * 1.8, r * 1.8))
	terrain.reserve(x, z, length * 0.5)


func small_mushrooms(x: float, z: float, n: int, cap: Color, glow := false) -> void:
	for m in n:
		var mp := ground(x + rng.randf_range(-0.6, 0.6), z + rng.randf_range(-0.6, 0.6))
		var mh := rng.randf_range(0.08, 0.2)
		k_world.add_cylinder(MeshKit.xf_at(mp), 0.025, 0.02, mh, 6, Color(0.96, 0.93, 0.85))
		var kk := k_glow if glow else k_world
		var cc := cap
		if glow:
			cc.a = 0.7
		kk.add_lathe(MeshKit.xf_at(mp + Vector3(0, mh, 0)), [Vector2(0.09, 0), Vector2(0.08, 0.04), Vector2(0.0, 0.08)], 10, cc, Callable(), true, false)


## A giant mushroom with a spotted cap; solid stem, cap fades for the camera.
func giant_mushroom(x: float, z: float, h: float, cap_col: Color, spot_col := Color(1, 0.97, 0.9), glow := false) -> void:
	var p := ground(x, z)
	var stem := MeshKit.new()
	var cap := MeshKit.new()
	var lean := Vector3(rng.randf_range(-0.12, 0.12), 1.0, rng.randf_range(-0.12, 0.12)).normalized()
	var sr := 0.16 + h * 0.07
	stem.add_lathe(Transform3D(MeshKit.basis_from_y(lean), p), [Vector2(sr * 1.6, -0.05), Vector2(sr * 1.15, 0.2), Vector2(sr, h * 0.5), Vector2(sr * 0.85, h)], 12, Color(0.96, 0.92, 0.82), func(_t: float, y: float, a: float) -> Color:
		return Color(0.96, 0.92, 0.82).darkened(0.08 * (0.5 + 0.5 * sin(a * 9.0 + y * 3.0))), true, false)
	var top := p + lean * h
	var cr := h * 0.55 + 0.4
	stem.add_lathe(MeshKit.xf_at(top + Vector3(0, -0.02, 0)), [Vector2(sr * 0.8, 0.0), Vector2(cr * 0.92, 0.02)], 16, Color(0.95, 0.88, 0.8), func(_t: float, _y: float, a: float) -> Color:
		return Color(0.88, 0.8, 0.72) if int(a * 16.0 / TAU) % 2 == 0 else Color(0.95, 0.88, 0.8), true, false)
	cap.add_lathe(MeshKit.xf_at(top, rng.randf() * TAU), [Vector2(cr, 0.0), Vector2(cr * 1.02, 0.1), Vector2(cr * 0.9, cr * 0.38), Vector2(cr * 0.55, cr * 0.62), Vector2(0.0, cr * 0.72)], 18, cap_col, Callable(), true, false)
	var spots_k := k_glow if glow else cap
	for i in 9:
		var a := rng.randf() * TAU
		var tt := rng.randf_range(0.25, 0.85)
		var rr := cr * lerpf(0.95, 0.3, tt)
		var yy := cr * lerpf(0.15, 0.66, tt)
		var sc := spot_col
		if glow:
			sc.a = 0.9
		spots_k.add_blob(MeshKit.xf_at(top + Vector3(cos(a) * rr, yy, sin(a) * rr)), Vector3(0.09, 0.05, 0.09) * (0.7 + h * 0.12), sc, 1, 0.1)
	var node := Node3D.new()
	node.name = "Mushroom"
	props_root.add_child(node)
	U.mesh_node(node, stem, Materials.world(), "Stem")
	var cmi := U.mesh_node(node, cap, Materials.world_glossy(), "Cap")
	if fader:
		fader.register(cmi, top + Vector3(0, cr * 0.3, 0), cr * 1.1)
	U.cylinder_collider(body, p, sr * 1.2, h)
	terrain.reserve(x, z, sr * 2.5)


## Glowing crystal cluster (emissive in both graphics profiles).
func crystals(x: float, z: float, s: float, col: Color, solid := true) -> void:
	var p := ground(x, z)
	var n := 4 + rng.randi() % 4
	for i in n:
		var dir := Vector3(rng.randf_range(-0.5, 0.5), 1.0, rng.randf_range(-0.5, 0.5)).normalized()
		var h := s * rng.randf_range(0.5, 1.2) * (1.4 if i == 0 else 1.0)
		var r := s * rng.randf_range(0.1, 0.18)
		var c := col.lerp(Color(1, 1, 1), rng.randf_range(0.0, 0.3))
		c.a = rng.randf_range(0.45, 0.8)
		var base := p + Vector3(rng.randf_range(-0.25, 0.25), -0.05, rng.randf_range(-0.25, 0.25)) * s
		k_glow.add_lathe(Transform3D(MeshKit.basis_from_y(dir), base), [Vector2(r, 0.0), Vector2(r, h * 0.7), Vector2(0.0, h)], 6, c, Callable(), true, false)
	if solid and s > 0.6:
		U.cylinder_collider(body, p, s * 0.35, s)
	terrain.reserve(x, z, s * 0.5)


func pond_water(i: int, deep: Color, shallow: Color, glow := 0.0) -> void:
	var pn: Vector4 = terrain.ponds[i]
	var m := Materials.water()
	m.set_shader_parameter("deep_color", deep)
	m.set_shader_parameter("shallow_color", shallow)
	m.set_shader_parameter("simple", low)
	var disc := CylinderMesh.new()
	disc.top_radius = pn.w + 0.15
	disc.bottom_radius = pn.w + 0.15
	disc.height = 0.02
	disc.radial_segments = 32
	disc.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = disc
	mi.position = Vector3(pn.x, DestTerrain.WATER_Y, pn.y)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if glow > 0.0:
		add_light(Vector3(pn.x, 0.4, pn.y), shallow, glow, pn.w + 3.0)
	# reeds and pebbles around the rim
	for r in 14:
		var a := TAU * r / 14.0 + rng.randf() * 0.3
		var rp := ground(pn.x + cos(a) * (pn.w + 0.25), pn.y + sin(a) * (pn.w + 0.25))
		if r % 2 == 0:
			k_world.add_blob(MeshKit.xf_at(rp, rng.randf() * TAU), Vector3(0.14, 0.08, 0.12), Color(0.6, 0.6, 0.58), 1, 0.2, r)
		else:
			for b in 3:
				k_foliage.add_stick(rp, rp + Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(0.35, 0.6), rng.randf_range(-0.08, 0.08)), 0.015, 0.006, Color(0.4, 0.55, 0.3), 4)


## A little wooden footbridge from a to b (walkable).
func bridge(a: Vector2, b: Vector2, width := 1.3) -> void:
	var pa := ground(a.x, a.y)
	var pb := ground(b.x, b.y)
	var dir := (pb - pa)
	var length := Vector2(dir.x, dir.z).length()
	var yaw := atan2(dir.x, dir.z)
	var mid := (pa + pb) * 0.5 + Vector3(0, 0.25, 0)
	var basis := Basis(Vector3.UP, yaw)
	var planks := int(length / 0.28)
	for i in planks:
		var t := (i + 0.5) / planks
		var arc := sin(t * PI) * 0.35
		var pp := pa.lerp(pb, t) + Vector3(0, 0.12 + arc, 0)
		k_world.add_box(Transform3D(basis, pp), Vector3(width, 0.06, 0.24), U.WOOD.lerp(U.WOOD_LIGHT, rng.randf() * 0.5), 0.015)
	for side in [-1.0, 1.0]:
		var off := basis * Vector3(side * width * 0.5, 0, 0)
		var prev := Vector3.INF
		for i in 6:
			var t := i / 5.0
			var pp := pa.lerp(pb, t) + off + Vector3(0, 0.12 + sin(t * PI) * 0.35, 0)
			k_world.add_stick(pp, pp + Vector3(0, 0.55, 0), 0.04, 0.035, U.WOOD_DARK, 5)
			if prev != Vector3.INF:
				k_world.add_stick(prev + Vector3(0, 0.5, 0), pp + Vector3(0, 0.5, 0), 0.03, 0.03, U.WOOD, 5)
			prev = pp
	U.box_collider(body, Transform3D(basis, mid - Vector3(0, 0.05, 0)), Vector3(width, 0.2, length + 0.4))


func lantern_post(x: float, z: float, col := Color(1.0, 0.8, 0.45), light := true) -> void:
	var p := ground(x, z)
	k_world.add_cylinder(MeshKit.xf_at(p), 0.05, 0.04, 1.5, 6, U.WOOD_DARK)
	k_world.add_stick(p + Vector3(0, 1.45, 0), p + Vector3(0.3, 1.5, 0), 0.03, 0.03, U.WOOD_DARK, 5)
	var lc := col
	lc.a = 1.0
	k_glow.add_blob(MeshKit.xf_at(p + Vector3(0.3, 1.32, 0)), Vector3(0.09, 0.12, 0.09), lc, 1, 0.0)
	k_world.add_lathe(MeshKit.xf_at(p + Vector3(0.3, 1.42, 0)), [Vector2(0.12, 0.0), Vector2(0.0, 0.1)], 6, Color(0.3, 0.28, 0.26))
	if light:
		add_light(p + Vector3(0.3, 1.3, 0), col, 1.2, 4.5)
	terrain.reserve(x, z, 0.3)


## Point lights are limited (Low: fewer and without shadows).
func add_light(pos: Vector3, col: Color, energy: float, rng_m: float) -> OmniLight3D:
	if lights >= (5 if low else 12):
		return null
	lights += 1
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng_m
	l.shadow_enabled = false
	add_child(l)
	return l


## Drifting glowing motes (fireflies, spores, sparkles).
func motes(count: int, col: Color, center: Vector3, extents: Vector3, size := 0.05) -> void:
	var p := CPUParticles3D.new()
	p.amount = count if not low else maxi(8, count / 2)
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.position = center
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.gravity = Vector3(0, 0.02, 0)
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.25
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0))
	curve.add_point(Vector2(0.2, 1))
	curve.add_point(Vector2(0.8, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	var m := SphereMesh.new()
	m.radius = size
	m.height = size * 2.0
	m.radial_segments = 6
	m.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.0
	m.material = mat
	p.mesh = m
	add_child(p)


## A small cottage with a pitched roof (village). Solid.
func cottage(x: float, z: float, yaw: float, size: Vector2, wall: Color, roof: Color, h := 1.6) -> void:
	var p := ground(x, z)
	var basis := Basis(Vector3.UP, yaw)
	var k := MeshKit.new()
	k.add_box(Transform3D(basis, p + Vector3(0, h * 0.5, 0)), Vector3(size.x, h, size.y), wall, 0.05)
	k.add_box(Transform3D(basis, p + Vector3(0, 0.12, 0)), Vector3(size.x + 0.15, 0.24, size.y + 0.15), U.STONE, 0.04)
	# roof: two slanted slabs
	var rh := size.x * 0.42
	for side in [-1.0, 1.0]:
		var slab := Transform3D(basis * Basis(Vector3.FORWARD, side * 0.78), p + basis * Vector3(side * size.x * 0.25, h + rh * 0.5, 0))
		k.add_box(slab, Vector3(size.x * 0.72, 0.12, size.y + 0.45), roof, 0.04)
	# gables
	for e in [-1.0, 1.0]:
		var g := p + basis * Vector3(0, h, e * size.y * 0.5)
		k.add_tri(Transform3D(basis, g), Vector3(-size.x * 0.5, 0, 0), Vector3(size.x * 0.5, 0, 0), Vector3(0, rh, 0), wall.darkened(0.06))
		k.add_tri(Transform3D(basis, g), Vector3(size.x * 0.5, 0, 0), Vector3(-size.x * 0.5, 0, 0), Vector3(0, rh, 0), wall.darkened(0.06))
	# door, windows, chimney
	var front := basis * Vector3(0, 0, size.y * 0.5 + 0.02)
	k.add_box(Transform3D(basis, p + front + Vector3(0, 0.55, 0)), Vector3(0.55, 1.0, 0.06), U.WOOD_DARK, 0.03)
	var wk := k_glow
	for sx in [-1.0, 1.0]:
		var wc := Color(1.0, 0.85, 0.5, 0.45)
		wk.add_box(Transform3D(basis, p + front + basis * Vector3(sx * size.x * 0.3, h * 0.6, 0.01)), Vector3(0.4, 0.36, 0.05), wc, 0.02)
		k.add_box(Transform3D(basis, p + front + basis * Vector3(sx * size.x * 0.3, h * 0.6, 0.03)), Vector3(0.46, 0.05, 0.05), U.WOOD, 0.01)
	k.add_box(Transform3D(basis, p + basis * Vector3(size.x * 0.25, h + rh * 0.9, -size.y * 0.2)), Vector3(0.3, 0.8, 0.3), U.STONE_DARK, 0.04)
	var node := Node3D.new()
	node.name = "Cottage"
	props_root.add_child(node)
	var mi := U.mesh_node(node, k, Materials.world(), "House")
	if fader:
		fader.register(mi, p + Vector3(0, h, 0), maxf(size.x, size.y) * 0.8)
	U.box_collider(body, Transform3D(basis, p + Vector3(0, h * 0.5, 0)), Vector3(size.x, h, size.y))
	terrain.reserve(x, z, maxf(size.x, size.y) * 0.75)


## A market stall with a striped awning.
func stall(x: float, z: float, yaw: float, awning: Color, goods: Array) -> void:
	var p := ground(x, z)
	var basis := Basis(Vector3.UP, yaw)
	k_world.add_box(Transform3D(basis, p + Vector3(0, 0.45, 0)), Vector3(1.8, 0.9, 0.8), U.WOOD, 0.04)
	for sx in [-0.85, 0.85]:
		for sz in [-0.35, 0.35]:
			k_world.add_cylinder(Transform3D(basis, p + basis * Vector3(sx, 0, sz)), 0.04, 0.04, 1.9, 6, U.WOOD_DARK)
	for i in 6:
		var c := awning if i % 2 == 0 else Color(0.98, 0.95, 0.88)
		k_world.add_box(Transform3D(basis * Basis(Vector3.RIGHT, 0.25), p + basis * Vector3(-0.75 + i * 0.3, 1.95, 0.05)), Vector3(0.3, 0.05, 1.1), c, 0.01)
	for i in goods.size():
		var g: Color = goods[i]
		k_world.add_blob(Transform3D(basis, p + basis * Vector3(-0.6 + i * 0.4, 0.98, 0.1)), Vector3(0.14, 0.1, 0.14), g, 1, 0.2, i)
	U.box_collider(body, Transform3D(basis, p + Vector3(0, 0.45, 0)), Vector3(1.8, 0.9, 0.8))
	terrain.reserve(x, z, 1.2)


func fence(a: Vector2, b: Vector2) -> void:
	var pa := ground(a.x, a.y)
	var pb := ground(b.x, b.y)
	var n := maxi(2, int(pa.distance_to(pb) / 0.9))
	var prev := Vector3.INF
	for i in n + 1:
		var pp := pa.lerp(pb, float(i) / n)
		pp.y = terrain.height_at(pp.x, pp.z)
		k_world.add_cylinder(MeshKit.xf_at(pp), 0.05, 0.045, 0.75, 6, U.WOOD)
		if prev != Vector3.INF:
			for hgt in [0.3, 0.6]:
				k_world.add_stick(prev + Vector3(0, hgt, 0), pp + Vector3(0, hgt, 0), 0.03, 0.03, U.WOOD_LIGHT, 4)
		prev = pp


# --- landing pad + balloon -----------------------------------------------------------------
var balloon: Balloon


func _landing_pad() -> void:
	var p := ground(landing.x, landing.z)
	var k := MeshKit.new()
	k.add_cylinder(MeshKit.xf_at(p + Vector3(0, 0.02, 0)), 2.0, 2.0, 0.12, 20, U.WOOD_LIGHT)
	for i in 10:
		var a := TAU * i / 10.0
		k.add_stick(p + Vector3(cos(a) * 1.9, 0.1, sin(a) * 1.9), p + Vector3(cos(a + 0.63) * 1.9, 0.1, sin(a + 0.63) * 1.9), 0.04, 0.04, U.WOOD_DARK, 4)
	U.mesh_node(props_root, k, Materials.world(), "LandingPad")
	balloon = Balloon.new()
	balloon.name = "ExpeditionBalloon"
	add_child(balloon)
	balloon.build(0.7, 0.9, resolver)
	balloon.position = p + Vector3(-0.2, 0.08, -0.6)
	if fader and balloon.envelope:
		for c in balloon.envelope.get_children():
			if c is MeshInstance3D:
				fader.register(c, balloon.envelope.global_position, balloon.envelope_radius * 1.1)
