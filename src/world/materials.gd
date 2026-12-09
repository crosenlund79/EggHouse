class_name Materials
extends RefCounted
## Shared materials for the diorama. Created once and reused.

static var _cache := {}


static func _shader_mat(key: String, path: String, params := {}) -> ShaderMaterial:
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = load(path)
	for k in params:
		m.set_shader_parameter(k, params[k])
	_cache[key] = m
	return m


static func world() -> ShaderMaterial:
	return _shader_mat("world", "res://shaders/world.gdshader")


static func world_glossy() -> ShaderMaterial:
	return _shader_mat("world_glossy", "res://shaders/world.gdshader", {"roughness_v": 0.35})


static func emissive() -> ShaderMaterial:
	## Vertex alpha drives emission (lit windows, embers, lanterns).
	return _shader_mat("emissive", "res://shaders/world.gdshader", {"emission_from_alpha": 3.0, "roughness_v": 0.5})


static func foliage() -> ShaderMaterial:
	return _shader_mat("foliage", "res://shaders/foliage.gdshader")


static func foliage_soft() -> ShaderMaterial:
	## Cloth / laundry / blankets: slower, gentler motion.
	return _shader_mat("foliage_soft", "res://shaders/foliage.gdshader", {"sway": 0.05, "sway_speed": 0.7, "backlight_tint": Color(0.3, 0.25, 0.2)})


static func grass() -> ShaderMaterial:
	return _shader_mat("grass", "res://shaders/grass.gdshader")


static func glass() -> ShaderMaterial:
	var m := _shader_mat("glass", "res://shaders/glass.gdshader")
	m.render_priority = 1
	return m


static func water() -> ShaderMaterial:
	## Not cached: every water surface owns its ripple state.
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/water.gdshader")
	return m


static func sunbeam() -> ShaderMaterial:
	return _shader_mat("sunbeam", "res://shaders/sunbeam.gdshader")


static func smoke(tint := Color(0.93, 0.93, 0.96)) -> ShaderMaterial:
	var key := "smoke_%s" % tint.to_html()
	var m := _shader_mat(key, "res://shaders/smoke.gdshader", {"tint": tint})
	return m
