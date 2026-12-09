class_name AmbientLife
extends Node3D
## Small living details: butterflies, chimney smoke, the swinging well
## bucket and the flickering greenhouse stove.

const L := preload("res://src/world/layout.gd")

var _butterflies: Array[Node3D] = []
var _bucket: Node3D
var _stove: OmniLight3D
var _t := 0.0


func build(chimney_top: Vector3, bucket: Node3D, stove: OmniLight3D) -> void:
	name = "AmbientLife"
	_bucket = bucket
	_stove = stove
	add_child(_smoke(chimney_top))
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	var wing_cols := [Color(0.98, 0.85, 0.35), Color(0.95, 0.95, 0.98), Color(0.6, 0.75, 0.98), Color(0.98, 0.6, 0.4), Color(0.85, 0.7, 0.98)]
	var homes := [Vector3(-9.5, 0, 4.5), Vector3(-1.5, 0, 6.5), Vector3(4.0, 0, -4.0), Vector3(-6.5, 0, -4.5), Vector3(9.5, 0, 7.5), Vector3(0.5, 0, -8.5), Vector3(-12.5, 0, 0.0)]
	for i in homes.size():
		var b := _butterfly(wing_cols[i % wing_cols.size()])
		b.set_meta("home", homes[i])
		b.set_meta("seed", rng.randf() * 100.0)
		b.position = homes[i] + Vector3(0, 0.8, 0)
		add_child(b)
		_butterflies.append(b)


func _butterfly(col: Color) -> Node3D:
	var root := Node3D.new()
	var body := MeshKit.new()
	body.add_blob(Transform3D(), Vector3(0.012, 0.012, 0.05), Color(0.2, 0.18, 0.15), 1, 0.0)
	var bm := MeshInstance3D.new()
	bm.mesh = body.commit(Materials.world())
	root.add_child(bm)
	for side in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.name = "WingL" if side < 0 else "WingR"
		var wk := MeshKit.new()
		wk.jitter = 0.0
		var dark := col.darkened(0.3)
		var s: float = side
		# fore and hind wing as small fans (double-sided via foliage material)
		wk.add_tri(Transform3D(), Vector3(0, 0, 0.01), Vector3(s * 0.09, 0, -0.05), Vector3(s * 0.1, 0, 0.04), col)
		wk.add_tri(Transform3D(), Vector3(0, 0, 0.0), Vector3(s * 0.065, 0, 0.07), Vector3(s * 0.02, 0, 0.08), dark)
		var wm := MeshInstance3D.new()
		wm.mesh = wk.commit(Materials.foliage())
		wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(wm)
		root.add_child(pivot)
	return root


func _smoke(top: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "ChimneySmoke"
	p.position = top
	p.amount = 18
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 8, 8))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.08
	pm.direction = Vector3(0.15, 1, 0.05)
	pm.spread = 10.0
	pm.initial_velocity_min = 0.35
	pm.initial_velocity_max = 0.5
	pm.gravity = Vector3(0.12, 0.05, 0.04)
	pm.damping_min = 0.05
	pm.damping_max = 0.1
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.3
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.25))
	curve.add_point(Vector2(0.5, 0.8))
	curve.add_point(Vector2(1, 1.3))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.scale_curve = ct
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.0))
	ramp.add_point(0.1, Color(1, 1, 1, 0.55))
	ramp.add_point(0.6, Color(1, 1, 1, 0.3))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = ramp
	pm.color_ramp = gt
	p.process_material = pm
	var sphere := SphereMesh.new()
	sphere.radius = 0.3
	sphere.height = 0.55
	sphere.radial_segments = 12
	sphere.rings = 6
	sphere.material = Materials.smoke(Color(0.95, 0.94, 0.96))
	p.draw_pass_1 = sphere
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _process(delta: float) -> void:
	_t += delta
	for b in _butterflies:
		var sd: float = b.get_meta("seed")
		var home: Vector3 = b.get_meta("home")
		var tt := _t * 0.35 + sd
		var target := home + Vector3(sin(tt) * 2.2 + sin(tt * 2.3) * 0.6, 0.0, cos(tt * 0.8) * 2.0 + cos(tt * 1.7) * 0.5)
		target.y = L.height_at(target.x, target.z) + 0.6 + sin(tt * 3.1) * 0.25 + 0.2 * sin(_t * 5.0 + sd)
		var vel := (target - b.position)
		b.position = b.position.lerp(target, clampf(delta * 1.5, 0.0, 1.0))
		if vel.length() > 0.01:
			var yaw := atan2(vel.x, vel.z)
			b.rotation.y = lerp_angle(b.rotation.y, yaw, clampf(delta * 4.0, 0.0, 1.0))
		var flap := sin(_t * 22.0 + sd) * 0.9 + 0.2
		(b.get_node("WingL") as Node3D).rotation.z = -flap
		(b.get_node("WingR") as Node3D).rotation.z = flap
	if _bucket:
		_bucket.rotation.z = sin(_t * 1.1) * 0.06
		_bucket.rotation.x = sin(_t * 0.8 + 1.0) * 0.04
	if _stove:
		_stove.light_energy = 1.3 + sin(_t * 7.0) * 0.15 + sin(_t * 13.0) * 0.1
