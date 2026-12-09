class_name Nest
extends Node3D
## The insulated bedding: a big straw nest with a patchwork quilt in a
## shallow dish, backed by hay bales. A low gap in the rim faces the path so
## the egg rolls in and out easily.

const L := preload("res://src/world/layout.gd")
const U := preload("res://src/world/build_util.gd")

var zone: TemperatureZone


func build(fader: OcclusionFader) -> void:
	name = "Nest"
	position = L.NEST
	var rng := RandomNumberGenerator.new()
	rng.seed = 314
	var straw := MeshKit.new()
	var quilt := MeshKit.new()
	quilt.jitter = 0.015
	var solid := MeshKit.new()
	var R := L.NEST_RADIUS + 0.12
	var open_yaw := L.NEST_OPENING_YAW
	var gap := deg_to_rad(42.0)
	var body := U.static_body(self)
	# the soft straw rim only stops the egg; the gardener can step over it
	var rim_body := U.static_body(self, "RimBody")
	rim_body.collision_layer = 32
	# straw rim built from overlapping tufts and loose straws
	var n := 54
	for i in n:
		var a := TAU * float(i) / n
		var da := absf(wrapf(a - open_yaw, -PI, PI))
		var low := da < gap
		var edge := clampf((da - gap) / 0.35, 0.0, 1.0)
		var h := 0.12 if low else lerpf(0.2, 0.36, edge)
		var p := Vector3(cos(a) * R, h * 0.45, sin(a) * R)
		p.y += L.height_at(L.NEST.x + p.x, L.NEST.z + p.z)
		var col := U.vary(U.STRAW if i % 3 else U.STRAW_DARK, rng, 0.05)
		solid.add_blob(MeshKit.xf_at(p, -a), Vector3(0.26, h, 0.34), col.lightened(0.08), 1, 0.3, i)
		if not low:
			BuildUtil.sphere_collider(rim_body, p + Vector3(0, 0.02, 0), 0.24)
		# loose straws sticking out
		var straws := 3 if low else 9
		for s in straws:
			var a2 := a + rng.randf_range(-0.08, 0.08)
			var base := Vector3(cos(a2) * (R + rng.randf_range(-0.2, 0.15)), p.y + rng.randf_range(-0.05, h * 0.6), sin(a2) * (R + rng.randf_range(-0.2, 0.15)))
			var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.0, 0.7), rng.randf_range(-1, 1)).normalized()
			straw.add_stick(base, base + dir * rng.randf_range(0.25, 0.5), 0.012, 0.006, U.vary(Color(0.95, 0.82, 0.5), rng, 0.08), 3)
	# patchwork quilt following the dish
	var patch_cols := [Color(0.93, 0.62, 0.62), Color(0.96, 0.91, 0.80), Color(0.66, 0.78, 0.62), Color(0.62, 0.76, 0.88), Color(0.95, 0.80, 0.45), Color(0.80, 0.66, 0.86)]
	var cell := 0.34
	var qn := 10
	var qr := L.NEST_RADIUS + 0.05
	var base_i := quilt.verts.size()
	var res := qn * 3
	for j in res + 1:
		for i in res + 1:
			var x := -qr + 2.0 * qr * float(i) / res
			var z := -qr + 2.0 * qr * float(j) / res
			var r := Vector2(x, z).length()
			var k := minf(1.0, qr / maxf(r, 0.001))
			x *= k
			z *= k
			var y := L.height_at(L.NEST.x + x, L.NEST.z + z) + 0.05 + sin(x * 9.0) * sin(z * 7.0) * 0.012
			var ci := int(floor((x + qr) / cell)) + int(floor((z + qr) / cell)) * 3
			var col: Color = patch_cols[posmod(ci, patch_cols.size())]
			var fx := fposmod(x + qr, cell) / cell
			var fz := fposmod(z + qr, cell) / cell
			if fx < 0.08 or fz < 0.08:
				col = col.darkened(0.25)
			quilt._add_vertex(Vector3(x, y, z), Vector3.UP, col)
	for j in res:
		for i in res:
			var a := base_i + j * (res + 1) + i
			var b := a + res + 1
			quilt.indices.append_array([a, a + 1, b, a + 1, b + 1, b])
	DioramaTerrain._recompute_normals(quilt)
	# a soft folded blanket draped over the back of the rim
	var back := open_yaw + PI
	for f in 3:
		var a := back + (f - 1) * 0.35
		var p := Vector3(cos(a) * (R + 0.05), 0.4 + f * 0.02, sin(a) * (R + 0.05))
		p.y += L.height_at(L.NEST.x + p.x, L.NEST.z + p.z)
		quilt.add_box(MeshKit.xf_at(p, -a + PI * 0.5, Vector3.ONE, Vector3(0.0, 0, 0.25)), Vector3(0.55, 0.06, 0.7), [Color(0.55, 0.70, 0.84), Color(0.92, 0.85, 0.72), Color(0.86, 0.55, 0.55)][f], 0.03)
	# fluffy wool tufts and a couple of feathers
	for i in 10:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.3, 1.2)
		var p := Vector3(cos(a) * r, 0.0, sin(a) * r)
		p.y = L.height_at(L.NEST.x + p.x, L.NEST.z + p.z) + 0.07
		quilt.add_blob(MeshKit.xf_at(p), Vector3(0.07, 0.04, 0.07), Color(0.98, 0.96, 0.92), 1, 0.4, i)
	# hay bales behind the nest
	for b in 5:
		var a := back + (b - 2) * 0.42
		var rr := R + 0.85
		var p := Vector3(cos(a) * rr, 0.0, sin(a) * rr)
		var stacked := b == 2
		p.y = L.height_at(L.NEST.x + p.x, L.NEST.z + p.z)
		_bale(solid, straw, Transform3D(Basis(Vector3.UP, -a + PI * 0.5), p + Vector3(0, 0.27, 0)), rng)
		BuildUtil.box_collider(body, Transform3D(Basis(Vector3.UP, -a + PI * 0.5), p + Vector3(0, 0.27, 0)), Vector3(1.0, 0.55, 0.55))
		if stacked:
			_bale(solid, straw, Transform3D(Basis(Vector3.UP, -a + PI * 0.5 + 0.1), p + Vector3(0, 0.82, 0)), rng)
	# lantern post next to the nest
	var lp := Vector3(cos(open_yaw + 0.9) * (R + 0.6), 0, sin(open_yaw + 0.9) * (R + 0.6))
	lp.y = L.height_at(L.NEST.x + lp.x, L.NEST.z + lp.z)
	solid.add_box(MeshKit.xf_at(lp + Vector3(0, 0.8, 0)), Vector3(0.1, 1.6, 0.1), U.WOOD, 0.02)
	solid.add_box(MeshKit.xf_at(lp + Vector3(0.2, 1.55, 0)), Vector3(0.45, 0.06, 0.06), U.WOOD, 0.01)
	solid.add_lathe(MeshKit.xf_at(lp + Vector3(0.38, 1.18, 0)), [Vector2(0.06, 0), Vector2(0.08, 0.04), Vector2(0.08, 0.2), Vector2(0.1, 0.22), Vector2(0.0, 0.3)], 6, U.IRON, Callable(), true, false)
	var glow := MeshKit.new()
	glow.add_blob(MeshKit.xf_at(lp + Vector3(0.38, 1.28, 0)), Vector3(0.055, 0.08, 0.055), Color(1.0, 0.8, 0.45, 1.0), 1, 0.0)
	BuildUtil.box_collider(body, MeshKit.xf_at(lp + Vector3(0, 0.8, 0)), Vector3(0.14, 1.6, 0.14))
	var straw_mi := U.mesh_node(self, straw, Materials.foliage(), "Straw")
	straw_mi.set_instance_shader_parameter("fade", 0.0)
	U.mesh_node(self, quilt, Materials.foliage_soft(), "Quilt")
	U.mesh_node(self, solid, Materials.world(), "Bales")
	U.mesh_node(self, glow, Materials.emissive(), "Lantern")
	var light := OmniLight3D.new()
	light.position = lp + Vector3(0.38, 1.3, 0)
	light.light_color = Color(1.0, 0.75, 0.45)
	light.light_energy = 0.7
	light.omni_range = 3.0
	add_child(light)
	zone = TemperatureZone.make_box("Nest", EggTemperature.Kind.INSULATE, Vector3(2.5, 1.4, 2.5), Vector3(0, 0.5, 0))
	zone.insulation_factor = 0.1
	add_child(zone)


func _bale(solid: MeshKit, straw: MeshKit, xf: Transform3D, rng: RandomNumberGenerator) -> void:
	solid.add_box(xf, Vector3(1.0, 0.55, 0.55), U.vary(U.STRAW, rng, 0.04), 0.12)
	for sx in [-0.25, 0.25]:
		solid.add_box(xf * MeshKit.xf_at(Vector3(sx, 0, 0)), Vector3(0.04, 0.57, 0.57), Color(0.55, 0.42, 0.28), 0.1)
	for i in 14:
		var p := xf * Vector3(rng.randf_range(-0.48, 0.48), rng.randf_range(-0.26, 0.26), 0.28 * (1 if rng.randf() < 0.5 else -1))
		var d := xf.basis * Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.5, 0.5), 0).normalized()
		straw.add_stick(p, p + d * rng.randf_range(0.08, 0.18), 0.008, 0.004, Color(0.95, 0.83, 0.52), 3)
