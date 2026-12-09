class_name Kitchen
extends Node3D
## A tiny outdoor kitchen: a pot on a brick hearth. Drop in one or two
## vegetables, cook, and take the meal (better than raw veg). Two different
## vegetables make a garden stew, two of the same a hearty stew.

const U := preload("res://src/world/build_util.gd")

var ingredients: Array[String] = []
var meal := {}
var cooking := 0.0
var resolver: AssetResolver
var _bubble: AudioStreamPlayer3D
var _steam: GPUParticles3D
var _fire: OmniLight3D
var _contents: Node3D


func build(res: AssetResolver) -> void:
	resolver = res
	var k := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	# brick hearth
	for row in 4:
		for i in 4:
			var off := 0.12 if row % 2 else 0.0
			k.add_box(MeshKit.xf_at(Vector3(-0.42 + i * 0.27 + off, 0.06 + row * 0.12, 0)), Vector3(0.25, 0.11, 0.6), U.vary(U.TERRACOTTA.darkened(0.1), rng, 0.06), 0.015)
	k.add_box(MeshKit.xf_at(Vector3(0, 0.5, 0)), Vector3(1.15, 0.05, 0.66), U.STONE, 0.02)
	k.add_box(MeshKit.xf_at(Vector3(0, 0.25, 0.31)), Vector3(0.38, 0.26, 0.02), Color(0.12, 0.08, 0.06), 0.0)
	# cast-iron pot
	k.add_lathe(MeshKit.xf_at(Vector3(-0.15, 0.52, 0)), [Vector2(0.16, 0.0), Vector2(0.24, 0.06), Vector2(0.25, 0.24), Vector2(0.27, 0.26)], 16, Color(0.22, 0.21, 0.23), Callable(), true, false)
	for sx in [-1.0, 1.0]:
		k.add_torus(Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-0.15 + sx * 0.27, 0.72, 0)), 0.05, 0.012, U.IRON, 8, 4)
	# chopping block with a knife
	k.add_box(MeshKit.xf_at(Vector3(0.33, 0.56, 0.02)), Vector3(0.34, 0.06, 0.26), U.WOOD_LIGHT, 0.02)
	k.add_box(MeshKit.xf_at(Vector3(0.33, 0.6, 0.02), 0.5), Vector3(0.2, 0.01, 0.04), Color(0.8, 0.82, 0.85), 0.0)
	# little shelf with jars behind
	k.add_box(MeshKit.xf_at(Vector3(0, 0.9, -0.36)), Vector3(1.1, 0.04, 0.16), U.WOOD, 0.01)
	for sx in [-0.5, 0.5]:
		k.add_box(MeshKit.xf_at(Vector3(sx, 0.7, -0.38)), Vector3(0.05, 0.44, 0.05), U.WOOD_DARK, 0.01)
	for i in 4:
		k.add_cylinder(MeshKit.xf_at(Vector3(-0.38 + i * 0.25, 0.92, -0.36)), 0.05, 0.05, 0.12, 8, [Color(0.95, 0.75, 0.4), Color(0.85, 0.4, 0.35), Color(0.6, 0.78, 0.45), Color(0.9, 0.9, 0.85)][i])
	U.mesh_node(self, k, Materials.world(), "Hearth")
	var body := U.static_body(self)
	U.box_collider(body, MeshKit.xf_at(Vector3(0, 0.4, 0)), Vector3(1.15, 0.8, 0.7))
	_contents = Node3D.new()
	_contents.position = Vector3(-0.15, 0.78, 0)
	add_child(_contents)
	_fire = OmniLight3D.new()
	_fire.light_color = Color(1.0, 0.6, 0.3)
	_fire.light_energy = 0.0
	_fire.omni_range = 2.0
	_fire.position = Vector3(0, 0.25, 0.5)
	add_child(_fire)
	_steam = GPUParticles3D.new()
	_steam.amount = 14
	_steam.lifetime = 2.0
	_steam.emitting = false
	_steam.position = Vector3(-0.15, 0.8, 0)
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 12.0
	pm.initial_velocity_min = 0.3
	pm.initial_velocity_max = 0.5
	pm.gravity = Vector3(0, 0.1, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	var curve := CurveTexture.new()
	var c := Curve.new()
	c.add_point(Vector2(0, 0.3))
	c.add_point(Vector2(1, 1.0))
	curve.curve = c
	pm.scale_curve = curve
	_steam.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.3, 0.3)
	q.material = Materials.smoke(Color(0.97, 0.97, 1.0))
	_steam.draw_pass_1 = q
	add_child(_steam)
	_bubble = AudioStreamPlayer3D.new()
	_bubble.unit_size = 4.0
	add_child(_bubble)
	Interactable.attach(self, Vector3(0, 0.0, 0.4), 1.6, _action, _use, 1.4)


func _process(delta: float) -> void:
	if cooking > 0.0 and Net.is_client():
		_fire.light_energy = 1.2 + sin(Time.get_ticks_msec() * 0.02) * 0.3
	elif cooking > 0.0:
		cooking -= Balance.scaled(delta)
		_fire.light_energy = 1.2 + sin(Time.get_ticks_msec() * 0.02) * 0.3
		if cooking <= 0.0:
			meal = Items.cook(ingredients)
			ingredients.clear()
			_bubble.stop()
			_fire.light_energy = 0.0
			_steam.amount_ratio = 0.5
			_show_contents()


func _show_contents() -> void:
	for ch in _contents.get_children():
		ch.queue_free()
	if not meal.is_empty():
		var v := Items.make_visual(meal)
		v.position.y = -0.12
		_contents.add_child(v)
		_steam.emitting = true
		return
	_steam.emitting = cooking > 0.0
	for i in ingredients.size():
		var v := Items.make_visual({"kind": "veg", "veg": ingredients[i]})
		v.position = Vector3(-0.06 + i * 0.12, -0.05, 0)
		v.scale = Vector3.ONE * 0.8
		_contents.add_child(v)


func _action(player: Node) -> String:
	var held: Dictionary = player.held
	if cooking > 0.0:
		return ""
	if not meal.is_empty():
		return "Take the %s" % Items.label(meal) if held.is_empty() else ""
	if held.get("kind", "") == "veg" and ingredients.size() < 2:
		return "Add %s to the pot" % Items.label(held)
	if held.is_empty() and not ingredients.is_empty():
		return "Cook %s" % Items.label(Items.cook(ingredients))
	return ""


func _use(player: Node) -> void:
	var held: Dictionary = player.held
	if cooking > 0.0:
		return
	if not meal.is_empty():
		if player.take(meal):
			meal = {}
			_steam.emitting = false
			_steam.amount_ratio = 1.0
			_show_contents()
		return
	if held.get("kind", "") == "veg" and ingredients.size() < 2:
		ingredients.append(str(held.get("veg", "carrot")))
		player.clear_held()
		player.play_action("work", 0.8)
		player.play_sound("chop")
		_show_contents()
		return
	if held.is_empty() and not ingredients.is_empty():
		cooking = Balance.COOK_SECONDS / (1.0 + 0.5 * Economy.lvl("kitchen"))
		player.play_action("work", cooking)
		if resolver:
			_bubble.stream = resolver.get_audio("cook_bubble", true)
			_bubble.play()
		_show_contents()


# --- network mirror -------------------------------------------------------------
func net_state() -> Dictionary:
	return {"i": ingredients.duplicate(), "m": meal, "c": cooking > 0.0}


func net_apply(d: Dictionary) -> void:
	var was_cooking := cooking > 0.0
	var now_cooking := bool(d.get("c", false))
	ingredients.assign(d.get("i", []))
	meal = d.get("m", {})
	cooking = 1.0 if now_cooking else 0.0
	if now_cooking and not was_cooking:
		if _bubble.stream:
			_bubble.play()
	elif not now_cooking and was_cooking:
		_bubble.stop()
		_fire.light_energy = 0.0
		_steam.amount_ratio = 0.5
	_show_contents()
