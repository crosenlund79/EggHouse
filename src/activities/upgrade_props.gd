class_name UpgradeProps
extends Node3D
## The visible side of homestead upgrades: small handcrafted props that
## appear around each station as its level rises, so an improved homestead
## is recognisable at a glance. Purely visual (no colliders); the gameplay
## effects live with each station via Economy.lvl().

const L := preload("res://src/world/layout.gd")

## Playground toys the creature uses on its own: [level, position, kind].
const TOYS := [
	[1, Vector3(11.0, 0.0, -0.3), "post"],
	[2, Vector3(12.9, 0.0, -2.0), "tunnel"],
	[3, Vector3(13.4, 0.0, 0.4), "swing"],
]

const WOOD := Color(0.62, 0.43, 0.29)
const COPPER := Color(0.85, 0.52, 0.32)
const WOOL := Color(0.97, 0.93, 0.85)

var _nodes := {}  # "id:level" -> Node3D
var _fader: OcclusionFader


func build(fader: OcclusionFader = null) -> void:
	name = "UpgradeProps"
	_fader = fader
	_greenhouse()
	_bedding()
	_garden()
	_watering()
	_kitchen()
	_playground()
	_sleeping()
	_tools()
	apply({})


func apply(levels: Dictionary) -> void:
	for key: String in _nodes:
		var parts := key.split(":")
		(_nodes[key] as Node3D).visible = int(levels.get(parts[0], 0)) >= int(parts[1])


static func ground(x: float, z: float) -> Vector3:
	return Vector3(x, L.height_at(x, z), z)


func _prop(id: String, level: int, at: Vector3, kit: MeshKit, yaw := 0.0) -> Node3D:
	var n := Node3D.new()
	n.name = "Upg_%s_%d" % [id, level]
	n.position = at
	n.rotation.y = yaw
	add_child(n)
	BuildUtil.mesh_node(n, kit, Materials.world(), "Mesh")
	_nodes["%s:%d" % [id, level]] = n
	return n


func _kit() -> MeshKit:
	var k := MeshKit.new()
	k.jitter = 0.03
	return k


func _greenhouse() -> void:
	# L1: a copper radiator stove with a thermostat dial inside the greenhouse
	var k := _kit()
	k.add_box(MeshKit.xf_at(Vector3(0, 0.35, 0)), Vector3(0.9, 0.7, 0.3), COPPER, 0.05)
	for i in 6:
		k.add_box(MeshKit.xf_at(Vector3(-0.35 + i * 0.14, 0.38, 0.17)), Vector3(0.05, 0.6, 0.06), COPPER.lightened(0.15), 0.01)
	k.add_stick(Vector3(0.3, 0.7, 0), Vector3(0.3, 2.6, 0), 0.05, 0.05, COPPER.darkened(0.2))
	k.add_cylinder(MeshKit.xf_at(Vector3(-0.3, 0.85, 0.12), 0.0, Vector3.ONE, Vector3(PI * 0.5, 0, 0)), 0.11, 0.11, 0.05, 14, Color(0.98, 0.95, 0.88))
	k.add_box(MeshKit.xf_at(Vector3(-0.3, 0.87, 0.16), 0.5), Vector3(0.015, 0.09, 0.01), Color(0.8, 0.2, 0.15), 0.0)
	var n := _prop("greenhouse", 1, ground(6.3, -8.2), k)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.6, 0.35)
	glow.light_energy = 0.8
	glow.omni_range = 2.5
	glow.position = Vector3(0, 0.5, 0.4)
	n.add_child(glow)
	# L2: sun reflector dishes along the south wall
	var k2 := _kit()
	for i in 3:
		var x := -1.6 + i * 1.6
		k2.add_stick(Vector3(x, 0, 0), Vector3(x, 0.9, 0), 0.04, 0.03, WOOD)
		k2.add_lathe(Transform3D(Basis(Vector3.RIGHT, -1.0), Vector3(x, 1.05, 0)), [Vector2(0.0, 0.0), Vector2(0.28, 0.06), Vector2(0.42, 0.16)], 16, Color(0.95, 0.88, 0.6), Callable(), false, false)
	_prop("greenhouse", 2, ground(8.2, -3.7), k2)


func _bedding() -> void:
	var c := L.NEST
	var k := _kit()
	k.add_torus(MeshKit.xf_at(Vector3(0, 0.32, 0)), L.NEST_RADIUS - 0.15, 0.16, WOOL, 22, 6)
	_prop("bedding", 1, ground(c.x, c.z), k)
	var k2 := _kit()
	var cols := [Color(0.95, 0.62, 0.62), Color(0.62, 0.78, 0.95), Color(0.98, 0.86, 0.5), Color(0.68, 0.88, 0.62)]
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		k2.add_blob(MeshKit.xf_at(Vector3(cos(a) * 0.55, 0.2, sin(a) * 0.55), a), Vector3(0.5, 0.07, 0.5), cols[i], 1, 0.05, i)
	_prop("bedding", 2, ground(c.x, c.z), k2)


func _garden() -> void:
	var k := _kit()
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.add_stick(Vector3(sx * 0.5, 0, sz * 0.5), Vector3(sx * 0.5, 0.6, sz * 0.5), 0.04, 0.04, WOOD.darkened(0.2))
	for y in [0.15, 0.35, 0.55]:
		k.add_box(MeshKit.xf_at(Vector3(0, y, 0.5)), Vector3(1.05, 0.12, 0.05), WOOD, 0.01)
		k.add_box(MeshKit.xf_at(Vector3(0, y, -0.5)), Vector3(1.05, 0.12, 0.05), WOOD, 0.01)
		k.add_box(MeshKit.xf_at(Vector3(0.5, y, 0)), Vector3(0.05, 0.12, 1.05), WOOD, 0.01)
		k.add_box(MeshKit.xf_at(Vector3(-0.5, y, 0)), Vector3(0.05, 0.12, 1.05), WOOD, 0.01)
	k.add_blob(MeshKit.xf_at(Vector3(0, 0.45, 0)), Vector3(0.45, 0.18, 0.45), Color(0.42, 0.3, 0.2), 1, 0.2)
	_prop("garden", 1, ground(-13.0, 2.3), k)
	# L2: a cheerful scarecrow and a glass cold frame
	var k2 := _kit()
	k2.add_stick(Vector3(0, 0, 0), Vector3(0, 1.9, 0), 0.04, 0.04, WOOD)
	k2.add_stick(Vector3(-0.55, 1.45, 0), Vector3(0.55, 1.45, 0), 0.03, 0.03, WOOD)
	k2.add_blob(MeshKit.xf_at(Vector3(0, 1.3, 0)), Vector3(0.22, 0.32, 0.16), Color(0.45, 0.6, 0.8), 1, 0.1)
	k2.add_blob(MeshKit.xf_at(Vector3(0, 1.78, 0)), Vector3(0.15, 0.15, 0.15), Color(0.95, 0.85, 0.6), 1, 0.08)
	k2.add_lathe(MeshKit.xf_at(Vector3(0, 1.9, 0)), [Vector2(0.3, 0), Vector2(0.14, 0.04), Vector2(0.12, 0.16), Vector2(0.0, 0.17)], 12, Color(0.92, 0.78, 0.45))
	k2.add_box(MeshKit.xf_at(Vector3(1.6, 0.2, 0.2)), Vector3(1.2, 0.4, 0.7), WOOD.lightened(0.1), 0.02)
	k2.add_box(MeshKit.xf_at(Vector3(1.6, 0.43, 0.2), 0.0, Vector3.ONE, Vector3(0.2, 0, 0)), Vector3(1.15, 0.03, 0.72), Color(0.75, 0.9, 0.95), 0.0)
	_prop("garden", 2, ground(-9.9, 8.6), k2)


func _watering() -> void:
	var k := _kit()
	BuildUtil.watering_can(k, MeshKit.xf_at(Vector3(0, 0, 0), 0.6, Vector3.ONE * 1.6))
	_prop("watering", 1, ground(-6.5, 1.6), k)
	var k2 := _kit()
	k2.add_cylinder(MeshKit.xf_at(Vector3(0, 0.0, 0)), 0.38, 0.42, 0.95, 16, WOOD)
	for y in [0.18, 0.78]:
		k2.add_torus(MeshKit.xf_at(Vector3(0, y, 0)), 0.42, 0.03, Color(0.4, 0.4, 0.42), 16, 4)
	k2.add_cylinder(MeshKit.xf_at(Vector3(0, 0.9, 0)), 0.36, 0.36, 0.02, 16, Color(0.45, 0.65, 0.8))
	for i in 3:
		var p := Vector3(-3.0 + i * 2.6, 0, 1.2)
		k2.add_stick(p, p + Vector3(0, 0.45, 0), 0.02, 0.02, Color(0.55, 0.55, 0.58))
		k2.add_blob(MeshKit.xf_at(p + Vector3(0, 0.48, 0)), Vector3(0.05, 0.04, 0.05), Color(0.7, 0.72, 0.75), 0, 0.0)
	_prop("watering", 2, ground(-6.6, 3.2), k2)


func _kitchen() -> void:
	var k := _kit()
	k.add_box(MeshKit.xf_at(Vector3(0, 1.2, 0)), Vector3(1.0, 0.06, 0.25), WOOD, 0.02)
	var jar_cols := [Color(0.9, 0.5, 0.3), Color(0.55, 0.75, 0.4), Color(0.95, 0.85, 0.4), Color(0.8, 0.35, 0.4)]
	for i in 4:
		k.add_cylinder(MeshKit.xf_at(Vector3(-0.36 + i * 0.24, 1.23, 0)), 0.07, 0.07, 0.16, 10, jar_cols[i])
	for i in 3:
		k.add_blob(MeshKit.xf_at(Vector3(-0.3 + i * 0.3, 0.95, 0.05)), Vector3(0.07, 0.16, 0.05), Color(0.45, 0.65, 0.35), 1, 0.3, i)
	k.add_stick(Vector3(-0.5, 0, -0.05), Vector3(-0.5, 1.3, -0.05), 0.03, 0.03, WOOD.darkened(0.2))
	k.add_stick(Vector3(0.5, 0, -0.05), Vector3(0.5, 1.3, -0.05), 0.03, 0.03, WOOD.darkened(0.2))
	_prop("kitchen", 1, ground(-9.6, -3.7), k)
	var k2 := _kit()
	k2.add_lathe(MeshKit.xf_at(Vector3(0, 0.0, 0)), [Vector2(0.0, 0.0), Vector2(0.35, 0.02), Vector2(0.38, 0.3), Vector2(0.33, 0.42)], 16, COPPER, Callable(), true, false)
	k2.add_torus(MeshKit.xf_at(Vector3(0, 0.42, 0)), 0.34, 0.03, COPPER.lightened(0.2), 16, 4)
	_prop("kitchen", 2, ground(-12.2, -3.9), k2)


func _playground() -> void:
	var c := L.PLAYGROUND
	# L1: sign + scratching post
	var k := _kit()
	var t0: Vector3 = TOYS[0][1]
	var p := t0 - c
	k.add_cylinder(MeshKit.xf_at(p), 0.35, 0.35, 0.08, 14, WOOD)
	k.add_cylinder(MeshKit.xf_at(p + Vector3(0, 0.08, 0)), 0.13, 0.13, 1.3, 12, Color(0.86, 0.74, 0.52))
	for i in 6:
		k.add_torus(MeshKit.xf_at(p + Vector3(0, 0.2 + i * 0.2, 0)), 0.135, 0.02, Color(0.78, 0.66, 0.45), 12, 4)
	k.add_blob(MeshKit.xf_at(p + Vector3(0, 1.45, 0)), Vector3(0.28, 0.12, 0.28), Color(0.9, 0.55, 0.55), 1, 0.1)
	k.add_stick(Vector3(-1.4, 0, 1.4), Vector3(-1.4, 1.1, 1.4), 0.04, 0.04, WOOD)
	k.add_box(MeshKit.xf_at(Vector3(-1.4, 1.1, 1.4), 0.4), Vector3(0.9, 0.35, 0.05), WOOD.lightened(0.1), 0.02)
	_prop("playground", 1, ground(c.x, c.z), k)
	var sign_l := Label3D.new()
	sign_l.text = "Playground"
	sign_l.font_size = 36
	sign_l.modulate = Color(0.4, 0.26, 0.2)
	sign_l.pixel_size = 0.005
	sign_l.position = Vector3(-1.4, 1.1, 1.43)
	sign_l.rotation.y = 0.4
	(_nodes["playground:1"] as Node3D).add_child(sign_l)
	# L2: tunnel
	var k2 := _kit()
	var t1: Vector3 = TOYS[1][1]
	k2.add_torus(Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, PI * 0.5), t1 - c + Vector3(0, 0, 0)), 0.5, 0.12, Color(0.55, 0.75, 0.9), 16, 6, PI)
	k2.add_torus(Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, PI * 0.5), t1 - c + Vector3(0.25, 0, -0.45)), 0.5, 0.12, Color(0.95, 0.7, 0.5), 16, 6, PI)
	_prop("playground", 2, ground(c.x, c.z), k2)
	# L3: swing frame
	var k3 := _kit()
	var t2: Vector3 = TOYS[2][1] - c
	k3.add_stick(t2 + Vector3(-0.9, 0, -0.3), t2 + Vector3(-0.8, 2.2, 0), 0.05, 0.05, WOOD)
	k3.add_stick(t2 + Vector3(-0.9, 0, 0.3), t2 + Vector3(-0.8, 2.2, 0), 0.05, 0.05, WOOD)
	k3.add_stick(t2 + Vector3(0.9, 0, -0.3), t2 + Vector3(0.8, 2.2, 0), 0.05, 0.05, WOOD)
	k3.add_stick(t2 + Vector3(0.9, 0, 0.3), t2 + Vector3(0.8, 2.2, 0), 0.05, 0.05, WOOD)
	k3.add_stick(t2 + Vector3(-0.85, 2.2, 0), t2 + Vector3(0.85, 2.2, 0), 0.05, 0.05, WOOD.darkened(0.15))
	k3.add_stick(t2 + Vector3(-0.3, 2.2, 0), t2 + Vector3(-0.3, 0.55, 0), 0.012, 0.012, Color(0.85, 0.8, 0.7))
	k3.add_stick(t2 + Vector3(0.3, 2.2, 0), t2 + Vector3(0.3, 0.55, 0), 0.012, 0.012, Color(0.85, 0.8, 0.7))
	k3.add_box(MeshKit.xf_at(t2 + Vector3(0, 0.52, 0)), Vector3(0.75, 0.06, 0.35), Color(0.9, 0.5, 0.45), 0.02)
	_prop("playground", 3, ground(c.x, c.z), k3)


func _sleeping() -> void:
	var c := L.NEST
	var k := _kit()
	k.add_stick(Vector3(0, 0, 0), Vector3(0, 1.6, 0), 0.04, 0.035, WOOD.darkened(0.2))
	k.add_stick(Vector3(0, 1.55, 0), Vector3(0.35, 1.55, 0), 0.025, 0.025, WOOD.darkened(0.2))
	k.add_box(MeshKit.xf_at(Vector3(0.35, 1.3, 0)), Vector3(0.18, 0.24, 0.18), Color(0.3, 0.3, 0.32), 0.02)
	var n := _prop("sleeping", 1, ground(c.x + L.NEST_RADIUS + 0.4, c.z - 0.8), k)
	var lamp := MeshInstance3D.new()
	var lk := _kit()
	lk.add_blob(Transform3D(), Vector3(0.07, 0.09, 0.07), Color(1.0, 0.85, 0.5), 1, 0.0)
	lamp.mesh = lk.commit(Materials.emissive())
	lamp.position = Vector3(0.35, 1.3, 0)
	n.add_child(lamp)
	var ol := OmniLight3D.new()
	ol.light_color = Color(1.0, 0.8, 0.5)
	ol.light_energy = 0.6
	ol.omni_range = 3.0
	ol.position = Vector3(0.35, 1.3, 0)
	n.add_child(ol)
	# L2: a little shingled roof on posts over the nest (open sides)
	var k2 := _kit()
	var r := L.NEST_RADIUS + 0.3
	for a in [0.8, 2.35, 3.9, 5.45]:
		k2.add_stick(Vector3(cos(a) * r, 0, sin(a) * r), Vector3(cos(a) * r, 2.6, sin(a) * r), 0.06, 0.05, WOOD)
	for sz in [-1.0, 1.0]:
		k2.add_quad(Transform3D(), Vector3(-r - 0.3, 2.6, sz * (r + 0.3)), Vector3(r + 0.3, 2.6, sz * (r + 0.3)), Vector3(r + 0.3, 3.3, 0), Vector3(-r - 0.3, 3.3, 0), Color(0.75, 0.42, 0.32))
	var roof := _prop("sleeping", 2, ground(c.x, c.z), k2)
	# fades like the other buildings when it hides the egg or a gardener
	if _fader:
		_fader.register(roof.get_node("Mesh") as GeometryInstance3D, roof.position + Vector3(0, 2.6, 0), r + 0.6)


func _tools() -> void:
	var c := L.TOOL_RACK
	var k := _kit()
	k.add_stick(Vector3(-0.7, 0.0, -0.1), Vector3(-0.75, 1.6, -0.15), 0.025, 0.02, WOOD)
	k.add_box(MeshKit.xf_at(Vector3(-0.75, 1.55, -0.15)), Vector3(0.4, 0.05, 0.08), Color(0.55, 0.55, 0.6), 0.01)
	k.add_stick(Vector3(0.75, 0.0, -0.1), Vector3(0.8, 1.6, -0.15), 0.025, 0.02, WOOD)
	k.add_blob(MeshKit.xf_at(Vector3(0.8, 1.62, -0.15)), Vector3(0.12, 0.06, 0.04), Color(0.55, 0.55, 0.6), 0, 0.0)
	_prop("tools", 1, ground(c.x, c.z), k)
	var k2 := _kit()
	k2.add_stick(Vector3(0, 0, 0), Vector3(0, 1.8, 0), 0.04, 0.035, WOOD.darkened(0.2))
	k2.add_stick(Vector3(0, 1.75, 0), Vector3(0.3, 1.75, 0), 0.025, 0.025, WOOD.darkened(0.2))
	k2.add_lathe(MeshKit.xf_at(Vector3(0.3, 1.45, 0)), [Vector2(0.14, 0), Vector2(0.12, 0.12), Vector2(0.07, 0.22), Vector2(0.0, 0.24)], 12, Color(0.92, 0.75, 0.35), Callable(), false, true)
	_prop("tools", 2, ground(c.x + 1.3, c.z - 0.3), k2)
