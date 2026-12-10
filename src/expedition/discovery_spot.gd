class_name DiscoverySpot
extends Node3D
## Something worth a closer look on an expedition: a rustling bush, a heap
## of leaves, a mossy stone, a ring of mushrooms, reeds, a hollow log or a
## glowing nest that holds a special egg. A faint glint gives it away.
## Searching is done by the host (Expedition.search); this node only shows
## the hiding place, the glint and the reveal (also mirrored on the guest).

signal searched(spot: DiscoverySpot, by: Node)

var hide := "leaves"
var egg_kind := ""          # a special egg waits here ("" = an item)
var item := ""              # fixed find for handcrafted spots ("" = random)
var sid := ""               # handcrafted spot id ("" = random spot)
var found := false
var resolver: AssetResolver
var _glint: MeshInstance3D
var _cover: Node3D
var _t := 0.0
var _light: OmniLight3D
var _sfx: AudioStreamPlayer3D


func build(hide_kind: String, egg := "", res: AssetResolver = null, low := false) -> void:
	hide = hide_kind
	egg_kind = egg
	resolver = res
	set_meta("net_dynamic", true)
	_cover = Node3D.new()
	add_child(_cover)
	var k := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(position))
	match hide:
		"bush":
			for i in 5:
				var a := TAU * i / 5.0 + rng.randf() * 0.5
				k.add_blob(MeshKit.xf_at(Vector3(cos(a) * 0.22, 0.24 + rng.randf() * 0.1, sin(a) * 0.22)), Vector3(0.28, 0.24, 0.28), Color(0.3, 0.5, 0.24).lerp(Color(0.42, 0.6, 0.28), rng.randf()), 1, 0.12, i)
			for i in 6:
				k.add_blob(MeshKit.xf_at(Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(0.3, 0.5), rng.randf_range(-0.35, 0.35))), Vector3.ONE * 0.04, Color(0.85, 0.2, 0.3), 0, 0.0)
		"stone":
			k.add_blob(MeshKit.xf_at(Vector3(0, 0.12, 0)), Vector3(0.36, 0.22, 0.3), Color(0.6, 0.58, 0.55), 2, 0.12, 3, 0.0, 0.4, func(n: Vector3, _w: Vector3) -> Color:
				return Color(0.42, 0.58, 0.3) if n.y > 0.6 else Color(0.6, 0.58, 0.55))
		"mushrooms":
			for i in 7:
				var a := TAU * i / 7.0
				var p := Vector3(cos(a) * 0.45, 0, sin(a) * 0.45)
				var h := rng.randf_range(0.1, 0.2)
				k.add_cylinder(MeshKit.xf_at(p), 0.03, 0.025, h, 6, Color(0.95, 0.92, 0.84))
				k.add_lathe(MeshKit.xf_at(p + Vector3(0, h, 0)), [Vector2(0.09, 0), Vector2(0.08, 0.04), Vector2(0.0, 0.08)], 10, Color(0.85, 0.35, 0.3), Callable(), true, false)
			k.add_blob(MeshKit.xf_at(Vector3(0, 0.03, 0)), Vector3(0.25, 0.05, 0.25), Color(0.4, 0.3, 0.2), 1, 0.2)
		"reeds":
			for i in 14:
				var p := Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
				var top := p + Vector3(rng.randf_range(-0.1, 0.1), rng.randf_range(0.5, 0.8), rng.randf_range(-0.1, 0.1))
				k.add_stick(p, top, 0.02, 0.006, Color(0.5, 0.62, 0.3), 4)
				if i % 3 == 0:
					k.add_blob(MeshKit.xf_at(top), Vector3(0.025, 0.07, 0.025), Color(0.45, 0.3, 0.18), 0, 0.0)
		"log":
			k.add_cylinder(Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(0, 0.2, 0)), 0.2, 0.18, 0.9, 10, Color(0.45, 0.32, 0.2))
			k.add_cylinder(Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(-0.46, 0.2, 0)), 0.14, 0.14, 0.02, 10, Color(0.2, 0.14, 0.1))
			k.add_blob(MeshKit.xf_at(Vector3(0.1, 0.36, 0)), Vector3(0.3, 0.06, 0.16), Color(0.4, 0.56, 0.28), 1, 0.2)
		"crystal":
			for i in 4:
				var d := Vector3(rng.randf_range(-0.4, 0.4), 1.0, rng.randf_range(-0.4, 0.4)).normalized()
				var c := Color(0.6, 0.85, 1.0)
				c.a = 0.5
				k.add_lathe(Transform3D(MeshKit.basis_from_y(d), Vector3(rng.randf_range(-0.15, 0.15), 0, rng.randf_range(-0.15, 0.15))), [Vector2(0.06, 0), Vector2(0.06, 0.25), Vector2(0, 0.35)], 6, c, Callable(), true, false)
		"crate":
			k.add_box(MeshKit.xf_at(Vector3(0, 0.2, 0), 0.3), Vector3(0.45, 0.4, 0.4), Color(0.62, 0.46, 0.28), 0.03)
			k.add_box(MeshKit.xf_at(Vector3(0, 0.41, 0), 0.3), Vector3(0.48, 0.04, 0.43), Color(0.5, 0.36, 0.22), 0.02)
		"pool":
			# a shallow puddle ringed with pebbles; something glints at the bottom
			var water := Color(0.35, 0.6, 0.72)
			k.add_blob(MeshKit.xf_at(Vector3(0, 0.015, 0)), Vector3(0.5, 0.02, 0.42), water, 2, 0.0)
			for i in 9:
				var a := TAU * i / 9.0 + rng.randf() * 0.3
				k.add_blob(MeshKit.xf_at(Vector3(cos(a) * 0.52, 0.04, sin(a) * 0.44)), Vector3(0.09, 0.06, 0.08) * rng.randf_range(0.8, 1.3), Color(0.6, 0.58, 0.55).lerp(Color(0.48, 0.5, 0.56), rng.randf()), 1, 0.15, i)
		"roots":
			# gnarled roots curling out of the ground
			for i in 5:
				var a := TAU * i / 5.0 + rng.randf() * 0.4
				var from := Vector3(cos(a) * 0.08, 0.32, sin(a) * 0.08)
				var mid := Vector3(cos(a) * 0.32, 0.16, sin(a) * 0.32)
				var to := Vector3(cos(a + 0.3) * 0.55, 0.0, sin(a + 0.3) * 0.55)
				k.add_stick(from, mid, 0.07, 0.05, Color(0.45, 0.32, 0.22), 6)
				k.add_stick(mid, to, 0.05, 0.02, Color(0.42, 0.3, 0.2), 6)
			k.add_blob(MeshKit.xf_at(Vector3(0, 0.3, 0)), Vector3(0.14, 0.12, 0.14), Color(0.4, 0.3, 0.2), 1, 0.15)
		"nest":
			pass
		_:
			# leaves
			for i in 9:
				var p := Vector3(rng.randf_range(-0.3, 0.3), 0.04 + i * 0.012, rng.randf_range(-0.3, 0.3))
				k.add_blob(MeshKit.xf_at(p, rng.randf() * TAU), Vector3(0.14, 0.025, 0.08), [Color(0.82, 0.5, 0.2), Color(0.7, 0.32, 0.18), Color(0.86, 0.7, 0.3)][i % 3], 0, 0.1)
	if not k.is_empty():
		var mi := MeshInstance3D.new()
		mi.mesh = k.commit(Materials.emissive() if hide == "crystal" else Materials.world())
		_cover.add_child(mi)
	if egg_kind != "":
		_build_nest(low)
	# the glint: a small sparkle that bobs above the hiding place
	_glint = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.22, 0.22)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = _star_texture()
	m.albedo_color = SpecialEggs.glow_of({"egg": egg_kind}) if egg_kind != "" else Color(1.0, 0.95, 0.7)
	m.no_depth_test = false
	q.material = m
	_glint.mesh = q
	_glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glint.position = Vector3(0, 0.7, 0)
	add_child(_glint)
	_sfx = AudioStreamPlayer3D.new()
	_sfx.unit_size = 7.0
	add_child(_sfx)
	Interactable.attach(self, Vector3.ZERO, 1.25, _action, _use, 1.0)


func _build_nest(low: bool) -> void:
	var col := SpecialEggs.glow_of({"egg": egg_kind})
	var k := MeshKit.new()
	k.add_torus(MeshKit.xf_at(Vector3(0, 0.08, 0)), 0.3, 0.1, Color(0.6, 0.46, 0.28), 14, 6)
	k.add_blob(MeshKit.xf_at(Vector3(0, 0.05, 0)), Vector3(0.3, 0.05, 0.3), Color(0.5, 0.38, 0.22), 1, 0.2)
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(Materials.world())
	_cover.add_child(mi)
	var e := MeshKit.new()
	var ec := col.lerp(Color(1, 1, 1), 0.45)
	ec.a = 0.35
	e.add_blob(MeshKit.xf_at(Vector3(0, 0.26, 0)), Vector3(0.17, 0.23, 0.17), ec, 2, 0.0)
	var em := MeshInstance3D.new()
	em.mesh = e.commit(Materials.emissive())
	em.name = "Egg"
	_cover.add_child(em)
	if not low:
		_light = OmniLight3D.new()
		_light.light_color = col
		_light.light_energy = 1.2
		_light.omni_range = 3.0
		_light.shadow_enabled = false
		_light.position = Vector3(0, 0.5, 0)
		add_child(_light)


static var _star_tex: Texture2D


static func _star_texture() -> Texture2D:
	if _star_tex:
		return _star_tex
	var s := 32
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var p := Vector2(x + 0.5 - s * 0.5, y + 0.5 - s * 0.5) / (s * 0.5)
			var r := p.length()
			var cross := maxf(maxf(0.0, 1.0 - absf(p.x) * 7.0) * (1.0 - absf(p.y)), maxf(0.0, 1.0 - absf(p.y) * 7.0) * (1.0 - absf(p.x)))
			var a := clampf(maxf(cross, (1.0 - r) * 0.6) * (1.0 - r * 0.5), 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	_star_tex = ImageTexture.create_from_image(img)
	return _star_tex


func _process(delta: float) -> void:
	_t += delta
	if _glint.visible:
		var tw := 0.5 + 0.5 * sin(_t * 2.6 + position.x)
		_glint.position.y = 0.65 + sin(_t * 1.7) * 0.06
		_glint.scale = Vector3.ONE * lerpf(0.55, 1.15, tw * tw)
		_glint.transparency = lerpf(0.65, 0.05, tw)
	if _light:
		_light.light_energy = 1.0 + sin(_t * 2.0) * 0.3


func label() -> String:
	if egg_kind != "":
		return "glowing nest"
	return {"bush": "rustling bush", "stone": "mossy stone", "mushrooms": "mushroom ring", "reeds": "reeds", "log": "hollow log", "crystal": "crystal cluster", "crate": "old crate", "pool": "shimmering pool", "roots": "tangle of roots"}.get(hide, "pile of leaves")


func _action(_p: Node) -> String:
	if found:
		return ""
	if egg_kind != "":
		return "Peek into the glowing nest"
	return "Search the " + label()


func _use(p: Node) -> void:
	if found:
		return
	searched.emit(self, p)


## Shown on every screen once the host has decided what was found.
func reveal(rare: bool, glow: Color) -> void:
	found = true
	_glint.visible = false
	if _light:
		var tw := create_tween()
		tw.tween_property(_light, "light_energy", 0.0, 1.2)
	var egg_mesh := _cover.get_node_or_null("Egg")
	if egg_mesh:
		var te := create_tween()
		te.tween_property(egg_mesh, "scale", Vector3.ONE * 0.01, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	var shake := create_tween()
	shake.tween_property(_cover, "rotation:z", 0.12, 0.08)
	shake.tween_property(_cover, "rotation:z", -0.1, 0.1)
	shake.tween_property(_cover, "rotation:z", 0.0, 0.12)
	_puff(glow if rare else Color(1, 0.95, 0.75), rare)
	if rare:
		_beacon(glow)
	_sound("rare_find" if rare else "discovery", -2.0 if rare else -6.0)
	NetSync.fx(self, "reveal", [rare, glow])


func _sound(key: String, db: float) -> void:
	if resolver == null:
		return
	var s := resolver.get_audio(key)
	if s:
		_sfx.stream = s
		_sfx.volume_db = db
		_sfx.play()


func _puff(col: Color, big: bool) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 40 if big else 16
	p.lifetime = 1.4
	p.explosiveness = 0.9
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.6 if big else 1.6
	p.gravity = Vector3(0, -1.5, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.14, 0.14)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = _star_texture()
	m.albedo_color = col
	m.vertex_color_use_as_albedo = true
	mesh.material = m
	p.mesh = mesh
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = g
	p.position = Vector3(0, 0.4, 0)
	add_child(p)
	p.emitting = true
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)


## A soft column of light so the other gardener can see where to come.
func _beacon(col: Color) -> void:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.25
	c.bottom_radius = 0.4
	c.height = 7.0
	c.cap_top = false
	c.cap_bottom = false
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(col.r, col.g, col.b, 0.0)
	c.material = m
	mi.mesh = c
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, 3.5, 0)
	add_child(mi)
	var tw := create_tween()
	tw.tween_property(m, "albedo_color:a", 0.45, 0.5)
	tw.tween_interval(4.5)
	tw.tween_property(m, "albedo_color:a", 0.0, 2.0)
	tw.tween_callback(mi.queue_free)
