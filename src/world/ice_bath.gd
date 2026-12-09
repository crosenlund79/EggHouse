class_name IceBath
extends Node3D
## The cooling station: a sunken stone pool of icy water with a gentle plank
## slipway, floating ice that drifts away from the egg, low cold mist,
## ripples and splashes.

signal splashed(world_pos: Vector3, strength: float)

const L := preload("res://src/world/layout.gd")
const U := preload("res://src/world/build_util.gd")

var zone: TemperatureZone
var egg: RigidBody3D
var _water_mat: ShaderMaterial
var _ripple_idx := 0
var _ice: Array[Node3D] = []
var _ice_vel: Array[Vector3] = []
var _splash: GPUParticles3D
var _water_area: Area3D
var _pool_half := Vector2.ZERO
var _was_in_water := false
var _splash_cooldown := 0.0


func build() -> void:
	name = "IceBath"
	var pool := L.ICE_POOL_RECT
	var chute := L.ICE_CHUTE_RECT
	var c := Vector3(pool.get_center().x, 0, pool.get_center().y)
	position = c
	_pool_half = pool.size * 0.5
	var hx := _pool_half.x
	var hz := _pool_half.y
	var floor_y := L.ICE_FLOOR
	var water_y := L.ICE_WATER
	var cx0 := chute.position.x - c.x   # chute start (ground level), local
	var cx1 := chute.end.x - c.x        # chute end (pool edge)
	var chw := chute.size.y * 0.5
	var rng := RandomNumberGenerator.new()
	rng.seed = 271
	var k := MeshKit.new()
	var frost := MeshKit.new()
	var body := U.static_body(self)
	var wall_t := 0.4
	var rim_top := 0.16
	var depth := rim_top - floor_y + 0.1
	var wy := (rim_top + floor_y - 0.1) * 0.5
	# pool walls (west wall split around the chute opening)
	var walls := [
		[Vector3(0, wy, -hz - wall_t * 0.5), Vector3(2 * hx + 2 * wall_t, depth, wall_t)],
		[Vector3(0, wy, hz + wall_t * 0.5), Vector3(2 * hx + 2 * wall_t, depth, wall_t)],
		[Vector3(hx + wall_t * 0.5, wy, 0), Vector3(wall_t, depth, 2 * hz)],
		[Vector3(-hx - wall_t * 0.5, wy, -(hz + chw) * 0.5), Vector3(wall_t, depth, hz - chw)],
		[Vector3(-hx - wall_t * 0.5, wy, (hz + chw) * 0.5), Vector3(wall_t, depth, hz - chw)],
	]
	# chute side walls, stepping down with the ramp
	for sz in [-1.0, 1.0]:
		walls.append([Vector3((cx0 + cx1) * 0.5, (rim_top - 0.06 + floor_y - 0.1) * 0.5, sz * (chw + wall_t * 0.5)), Vector3(cx1 - cx0 + 0.02, rim_top - 0.06 - floor_y + 0.1, wall_t)])
	for w in walls:
		k.add_box(MeshKit.xf_at(w[0]), w[1], U.STONE_DARK, 0.03)
		BuildUtil.box_collider(body, MeshKit.xf_at(w[0]), w[1])
	# capstones along every wall top
	var caps := []
	for sx in range(-int(hx / 0.45) - 1, int(hx / 0.45) + 2):
		caps.append([Vector3(sx * 0.45, rim_top, -hz - wall_t * 0.5), 0.0])
		caps.append([Vector3(sx * 0.45, rim_top, hz + wall_t * 0.5), 0.0])
	for sz2 in range(-int(hz / 0.45), int(hz / 0.45) + 1):
		caps.append([Vector3(hx + wall_t * 0.5, rim_top, sz2 * 0.45), PI * 0.5])
		if absf(sz2 * 0.45) > chw + 0.1:
			caps.append([Vector3(-hx - wall_t * 0.5, rim_top, sz2 * 0.45), PI * 0.5])
	var steps := int((cx1 - cx0) / 0.45)
	for i in steps + 1:
		var x := cx0 + i * (cx1 - cx0) / steps
		for sz in [-1.0, 1.0]:
			caps.append([Vector3(x, rim_top - 0.04, sz * (chw + wall_t * 0.5)), 0.0])
	for cp in caps:
		var p: Vector3 = cp[0]
		k.add_box(MeshKit.xf_at(p + Vector3(rng.randf_range(-0.02, 0.02), 0, rng.randf_range(-0.02, 0.02)), cp[1] + rng.randf_range(-0.06, 0.06)), Vector3(0.46, 0.14, 0.5), U.vary(U.STONE, rng, 0.07), 0.05)
		if rng.randf() < 0.6:
			frost.add_blob(MeshKit.xf_at(p + Vector3(rng.randf_range(-0.15, 0.15), 0.07, rng.randf_range(-0.15, 0.15))), Vector3(0.12, 0.025, 0.1), Color(0.9, 0.96, 1.0), 1, 0.3, rng.randi() % 99)
	# tiled floor
	k.add_box(MeshKit.xf_at(Vector3(0, floor_y - 0.05, 0)), Vector3(2 * hx, 0.1, 2 * hz), Color(0.55, 0.7, 0.75), 0.0)
	for i in 6:
		for j in 6:
			k.add_box(MeshKit.xf_at(Vector3(-hx + (i + 0.5) * hx / 3.0, floor_y + 0.005, -hz + (j + 0.5) * hz / 3.0)), Vector3(hx / 3.0 - 0.04, 0.02, hz / 3.0 - 0.04), U.vary(Color(0.68, 0.84, 0.88), rng, 0.04), 0.01)
	BuildUtil.box_collider(body, MeshKit.xf_at(Vector3(0, floor_y - 0.1, 0)), Vector3(2 * hx, 0.2, 2 * hz))
	# plank slipway
	var rise := floor_y
	var run := cx1 - cx0
	var slope := atan2(-rise, run)
	var rlen := sqrt(run * run + rise * rise)
	var rxf := Transform3D(Basis(Vector3.BACK, -slope), Vector3((cx0 + cx1) * 0.5, rise * 0.5 - 0.04, 0))
	BuildUtil.box_collider(body, rxf, Vector3(rlen + 0.15, 0.08, chw * 2.0))
	k.add_box(rxf * MeshKit.xf_at(Vector3(0, -0.02, 0)), Vector3(rlen + 0.1, 0.06, chw * 2.0), U.WOOD_DARK, 0.01)
	var planks := int(rlen / 0.24)
	for i in planks:
		var px := -rlen * 0.5 + (i + 0.5) * rlen / planks
		k.add_box(rxf * MeshKit.xf_at(Vector3(px, 0.025, 0)), Vector3(rlen / planks - 0.03, 0.04, chw * 2.0 - 0.06), U.vary(U.WOOD_LIGHT, rng, 0.06), 0.012)
	# ice blocks stacked beside the pool, plus a crate and tools
	var ice := MeshKit.new()
	ice.jitter = 0.02
	for i in 5:
		var p := Vector3(hx + 0.75 + (i % 2) * 0.1, 0.18 + (i / 2) * 0.32 - (0.0 if i < 2 else 0.0), -hz + 0.4 + (i % 3) * 0.34)
		if i >= 3:
			p = Vector3(hx + 0.8, 0.5, -hz + 0.55 + (i - 3) * 0.35)
		ice.add_box(MeshKit.xf_at(p, rng.randf_range(-0.2, 0.2)), Vector3(0.34, 0.3, 0.32), Color(0.84, 0.94, 1.0), 0.05)
	BuildUtil.box_collider(body, MeshKit.xf_at(Vector3(hx + 0.8, 0.35, -hz + 0.7)), Vector3(0.5, 0.7, 1.1))
	U.crate(k, MeshKit.xf_at(Vector3(hx + 0.8, 0, hz - 0.2), 0.2), 0.5)
	for i in 3:
		ice.add_box(MeshKit.xf_at(Vector3(hx + 0.8 + rng.randf_range(-0.1, 0.1), 0.55 + i * 0.02, hz - 0.2 + rng.randf_range(-0.1, 0.1)), rng.randf() * TAU), Vector3(0.18, 0.12, 0.16), Color(0.84, 0.94, 1.0), 0.04)
	BuildUtil.box_collider(body, MeshKit.xf_at(Vector3(hx + 0.8, 0.25, hz - 0.2)), Vector3(0.55, 0.5, 0.55))
	# ice pick leaning on the crate, a folded towel on the rim
	k.add_stick(Vector3(hx + 0.5, 0.0, hz + 0.25), Vector3(hx + 0.55, 0.85, hz - 0.05), 0.025, 0.02, U.WOOD, 5)
	k.add_box(MeshKit.xf_at(Vector3(hx + 0.55, 0.87, hz - 0.06), 0.0, Vector3.ONE, Vector3(0.3, 0, 0)), Vector3(0.05, 0.05, 0.3), U.IRON, 0.01)
	k.add_box(MeshKit.xf_at(Vector3(0.3, rim_top + 0.1, hz + wall_t * 0.5), 0.1), Vector3(0.55, 0.06, 0.34), Color(0.95, 0.92, 0.86), 0.03)
	k.add_box(MeshKit.xf_at(Vector3(0.3, rim_top + 0.135, hz + wall_t * 0.5), 0.1), Vector3(0.55, 0.012, 0.06), Color(0.45, 0.62, 0.82), 0.0)
	U.mesh_node(self, k, Materials.world(), "Basin")
	var frost_mi := U.mesh_node(self, frost, Materials.world_glossy(), "Frost")
	frost_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ice_mat := _ice_material()
	var ice_mi := MeshInstance3D.new()
	ice_mi.name = "IceBlocks"
	ice_mi.mesh = ice.commit(ice_mat)
	add_child(ice_mi)
	# floating ice cubes
	for i in 7:
		var cube := MeshInstance3D.new()
		var ck := MeshKit.new()
		var s := rng.randf_range(0.16, 0.3)
		ck.add_box(Transform3D(), Vector3(s, s * 0.7, s * rng.randf_range(0.8, 1.1)), Color(0.86, 0.95, 1.0), 0.04)
		cube.mesh = ck.commit(ice_mat)
		cube.position = Vector3(rng.randf_range(-hx + 0.3, hx - 0.3), water_y, rng.randf_range(-hz + 0.3, hz - 0.3))
		cube.rotation.y = rng.randf() * TAU
		cube.set_meta("phase", rng.randf() * TAU)
		add_child(cube)
		_ice.append(cube)
		_ice_vel.append(Vector3.ZERO)
	# water surface (covers the pool and the flooded end of the slipway)
	var water := MeshInstance3D.new()
	water.name = "Water"
	var plane := PlaneMesh.new()
	var wx0 := cx0 + run * (water_y / floor_y) - 0.05
	plane.size = Vector2(hx - wx0, 2 * hz)
	plane.subdivide_width = 1
	plane.subdivide_depth = 1
	water.mesh = plane
	water.position = Vector3((wx0 + hx) * 0.5, water_y, 0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water_mat = Materials.water()
	water.material_override = _water_mat
	add_child(water)
	set_meta("water_center_local", water.position)
	# cold mist and a faint cool light
	add_child(_mist(Vector3(0, water_y + 0.12, 0), Vector3(hx * 0.8, 0.05, hz * 0.8)))
	var cold := OmniLight3D.new()
	cold.position = Vector3(0, 0.6, 0)
	cold.light_color = Color(0.6, 0.82, 1.0)
	cold.light_energy = 0.6
	cold.omni_range = 3.4
	add_child(cold)
	# splash particles
	_splash = _splash_particles()
	add_child(_splash)
	# zones
	zone = TemperatureZone.make_box("Ice bath", EggTemperature.Kind.COOL, Vector3(2 * hx, 0.9, 2 * hz), Vector3(0, floor_y + 0.35, 0))
	zone.target_temperature = 1.0
	zone.rate = 0.05
	add_child(zone)
	_water_area = Area3D.new()
	_water_area.name = "WaterVolume"
	_water_area.collision_layer = 8
	_water_area.collision_mask = 4
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(hx - wx0, 0.6, 2 * hz)
	cs.shape = sh
	cs.position = Vector3((wx0 + hx) * 0.5, water_y - 0.3, 0)
	_water_area.add_child(cs)
	add_child(_water_area)


func is_egg_in_water() -> bool:
	return egg != null and _water_area.overlaps_body(egg)


func _ice_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.albedo_color = Color(1, 1, 1, 0.78)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	m.roughness = 0.12
	m.metallic_specular = 0.8
	m.rim_enabled = true
	m.rim = 0.6
	m.rim_tint = 0.3
	m.emission_enabled = true
	m.emission = Color(0.55, 0.75, 0.9)
	m.emission_energy_multiplier = 0.15
	return m


func _mist(center: Vector3, ext: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "ColdMist"
	p.position = center
	p.amount = 14
	p.lifetime = 7.0
	p.preprocess = 7.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = ext
	pm.gravity = Vector3(0.03, 0.01, 0)
	pm.initial_velocity_min = 0.01
	pm.initial_velocity_max = 0.05
	pm.spread = 180.0
	pm.scale_min = 0.8
	pm.scale_max = 1.5
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.0))
	ramp.add_point(0.35, Color(1, 1, 1, 0.18))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = ramp
	pm.color_ramp = gt
	p.process_material = pm
	var sphere := SphereMesh.new()
	sphere.radius = 0.35
	sphere.height = 0.25
	sphere.radial_segments = 12
	sphere.rings = 6
	sphere.material = Materials.smoke(Color(0.9, 0.96, 1.0))
	p.draw_pass_1 = sphere
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _splash_particles() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "Splash"
	p.emitting = false
	p.one_shot = true
	p.amount = 48
	p.lifetime = 1.1
	p.explosiveness = 0.92
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = 0.4
	pm.emission_ring_inner_radius = 0.2
	pm.emission_ring_height = 0.02
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 35.0
	pm.initial_velocity_min = 1.4
	pm.initial_velocity_max = 2.8
	pm.gravity = Vector3(0, -9.0, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.95))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = ramp
	pm.color_ramp = gt
	p.process_material = pm
	var drop := SphereMesh.new()
	drop.radius = 0.035
	drop.height = 0.07
	drop.radial_segments = 6
	drop.rings = 3
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.85, 0.95, 1.0)
	mat.roughness = 0.05
	mat.emission_enabled = true
	mat.emission = Color(0.6, 0.8, 0.9)
	mat.emission_energy_multiplier = 0.3
	drop.material = mat
	p.draw_pass_1 = drop
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func splash(world_pos: Vector3, strength: float) -> void:
	var local := to_local(world_pos)
	var wc: Vector3 = get_meta("water_center_local")
	var rip := Vector4(local.x - wc.x, local.z - wc.z, Time.get_ticks_msec() / 1000.0, clampf(strength, 0.2, 1.0))
	_water_mat.set_shader_parameter("ripple%d" % _ripple_idx, rip)
	_ripple_idx = (_ripple_idx + 1) % 4
	if strength > 0.35:
		_splash.position = Vector3(local.x, L.ICE_WATER + 0.02, local.z)
		var pm := _splash.process_material as ParticleProcessMaterial
		pm.initial_velocity_max = lerpf(1.6, 3.2, clampf(strength, 0.0, 1.0))
		_splash.restart()
		_splash.emitting = true
	splashed.emit(world_pos, strength)


func _process(delta: float) -> void:
	_water_mat.set_shader_parameter("time_now", Time.get_ticks_msec() / 1000.0)
	_splash_cooldown = maxf(0.0, _splash_cooldown - delta)
	var t := Time.get_ticks_msec() / 1000.0
	var egg_local := Vector3(1e6, 0, 0)
	var egg_speed := 0.0
	if egg:
		egg_local = to_local(egg.global_position)
		egg_speed = egg.linear_velocity.length()
	# entering / moving through water
	var in_water := is_egg_in_water()
	if in_water and not _was_in_water:
		splash(egg.global_position, clampf(egg_speed / 2.0 + 0.3, 0.3, 1.0))
		_splash_cooldown = 0.6
	elif in_water and egg_speed > 0.6 and _splash_cooldown <= 0.0:
		splash(egg.global_position, clampf(egg_speed / 3.0, 0.15, 0.4))
		_splash_cooldown = 0.45
	_was_in_water = in_water
	# floating ice: bob gently and drift away from the egg
	for i in _ice.size():
		var cube := _ice[i]
		var ph: float = cube.get_meta("phase")
		var v := _ice_vel[i]
		var d := Vector2(cube.position.x - egg_local.x, cube.position.z - egg_local.z)
		if d.length() < 0.8 and in_water:
			var push := d.normalized() * (0.8 - d.length()) * 3.0
			v += Vector3(push.x, 0, push.y) * delta * 4.0
		v *= exp(-delta * 1.2)
		var p := cube.position + v * delta
		var lim := _pool_half - Vector2(0.2, 0.2)
		if absf(p.x) > lim.x:
			v.x *= -0.5
			p.x = clampf(p.x, -lim.x, lim.x)
		if absf(p.z) > lim.y:
			v.z *= -0.5
			p.z = clampf(p.z, -lim.y, lim.y)
		p.y = L.ICE_WATER + sin(t * 1.3 + ph) * 0.015 - 0.02
		cube.position = p
		cube.rotation.x = sin(t * 0.9 + ph) * 0.05
		cube.rotation.z = cos(t * 1.1 + ph) * 0.05
		cube.rotation.y += v.length() * delta * 0.8
		_ice_vel[i] = v
