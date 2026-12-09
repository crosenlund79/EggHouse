class_name Balloon
extends Node3D
## A big, friendly cartoon hot-air balloon with a basket sized for the
## creature it carries away. Purely visual; the farewell sequence moves it.

const U := preload("res://src/world/build_util.gd")

var basket_radius := 0.8
var basket_height := 0.7
var envelope_radius := 3.0
var passenger_radius := 0.5
var passenger_height := 1.0
var _flame: MeshInstance3D
var _light: OmniLight3D
var _burner: AudioStreamPlayer3D
var _t := 0.0
var _burn := 0.0
var envelope: Node3D
var basket: Node3D


func build(creature_radius: float, creature_height: float, res: AssetResolver) -> void:
	passenger_radius = creature_radius
	passenger_height = creature_height
	basket_radius = clampf(creature_radius * 1.15 + 0.2, 0.6, 2.6)
	basket_height = clampf(creature_height * 0.28, 0.45, 1.3)
	envelope_radius = clampf(basket_radius * 2.4 + 1.2, 2.6, 7.5)
	basket = Node3D.new()
	add_child(basket)
	var k := MeshKit.new()
	k.jitter = 0.04
	var br := basket_radius
	var bh := basket_height
	k.add_lathe(Transform3D(), [Vector2(br * 0.9, 0.0), Vector2(br, bh * 0.85), Vector2(br * 1.04, bh)], 22, Color(0.72, 0.52, 0.3), func(_t2: float, y: float, a: float) -> Color:
		var weave := 0.5 + 0.5 * sin(a * 22.0 + floor(y * 14.0) * PI)
		return Color(0.72, 0.52, 0.3).darkened(0.18 * weave), true, false)
	k.add_torus(MeshKit.xf_at(Vector3(0, bh, 0)), br * 1.04, 0.06, Color(0.55, 0.36, 0.2), 22, 5)
	k.add_torus(MeshKit.xf_at(Vector3(0, 0.05, 0)), br * 0.9, 0.05, Color(0.55, 0.36, 0.2), 22, 5)
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(Materials.world())
	basket.add_child(mi)
	# envelope: a striped teardrop
	envelope = Node3D.new()
	var er := envelope_radius
	# the skirt (lowest point, ~1.1 radii below the centre) hangs clear above
	# the passenger's head, so the envelope never swallows basket or creature
	var ey := maxf(bh + 1.4, creature_height + 0.7) + er * 1.1
	envelope.position.y = ey
	add_child(envelope)
	var ek := MeshKit.new()
	ek.jitter = 0.02
	var prof := []
	for i in 13:
		var t := float(i) / 12.0
		var ang := lerpf(-PI * 0.38, PI * 0.5, t)
		var r := cos(ang) * er
		if t < 0.15:
			r = lerpf(er * 0.22, cos(lerpf(-PI * 0.38, PI * 0.5, 0.15)) * er, t / 0.15)
		prof.append(Vector2(maxf(r, 0.02), sin(ang) * er * 1.05 + (0.0 if t >= 0.15 else -er * 0.12 * (1.0 - t / 0.15))))
	var stripes := [Color(0.97, 0.45, 0.42), Color(0.99, 0.93, 0.82), Color(0.42, 0.72, 0.85), Color(0.99, 0.93, 0.82), Color(0.99, 0.78, 0.35), Color(0.99, 0.93, 0.82)]
	ek.add_lathe(Transform3D(), prof, 36, Color.WHITE, func(_t2: float, _y: float, a: float) -> Color:
		var idx := int(floor(a / TAU * 12.0)) % 12
		return stripes[idx % stripes.size()], false, true)
	# a band of little hearts around the middle
	for i in 12:
		var a := TAU * (i + 0.5) / 12.0
		ek.add_blob(MeshKit.xf_at(Vector3(cos(a) * er * 0.99, er * 0.05, sin(a) * er * 0.99), -a), Vector3(0.05, er * 0.07, er * 0.07), Color(0.98, 0.5, 0.6), 1, 0.0)
	var emi := MeshInstance3D.new()
	emi.mesh = ek.commit(Materials.world())
	envelope.add_child(emi)
	# ropes from basket rim to the envelope skirt
	var rk := MeshKit.new()
	var p0: Vector2 = prof[0]
	var skirt_y := ey + p0.y
	var skirt_r: float = prof[0].x
	for i in 8:
		var a := TAU * i / 8.0
		rk.add_stick(Vector3(cos(a) * br, bh, sin(a) * br), Vector3(cos(a) * skirt_r, skirt_y, sin(a) * skirt_r), 0.02, 0.02, Color(0.45, 0.35, 0.25), 3)
	# burner frame
	rk.add_box(MeshKit.xf_at(Vector3(0, skirt_y - 0.15, 0)), Vector3(0.36, 0.2, 0.36), U.IRON, 0.03)
	var rmi := MeshInstance3D.new()
	rmi.mesh = rk.commit(Materials.world())
	add_child(rmi)
	_flame = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.16
	cone.height = 0.7
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.7, 0.25, 0.85)
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.emission_enabled = true
	fm.emission = Color(1.0, 0.55, 0.15)
	cone.material = fm
	_flame.mesh = cone
	_flame.position.y = skirt_y + 0.25
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flame)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.6, 0.3)
	_light.omni_range = er * 1.4
	_light.position.y = skirt_y + 0.6
	add_child(_light)
	_burner = AudioStreamPlayer3D.new()
	_burner.unit_size = 14.0
	_burner.max_distance = 80.0
	if res:
		_burner.stream = res.get_audio("balloon_burner")
	_burner.position.y = skirt_y
	add_child(_burner)


func basket_floor() -> Vector3:
	return global_position + Vector3(0, 0.12, 0)


func burn(seconds := 1.4) -> void:
	NetSync.fx(self, "burn", [seconds])
	_burn = seconds
	if _burner.stream:
		_burner.play()


func _process(delta: float) -> void:
	_t += delta
	_burn = maxf(0.0, _burn - delta)
	var f := 0.25 + (0.75 if _burn > 0.0 else 0.0)
	_flame.scale = Vector3(1, f * (1.0 + sin(_t * 31.0) * 0.12), 1)
	_light.light_energy = f * 2.5 * (1.0 + sin(_t * 23.0) * 0.1)
	envelope.rotation.z = sin(_t * 0.6) * 0.03
	envelope.rotation.x = sin(_t * 0.45) * 0.025
