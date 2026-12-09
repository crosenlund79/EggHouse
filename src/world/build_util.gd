class_name BuildUtil
extends RefCounted
## Helpers shared by the world builders: mesh nodes, colliders, palette.

# Palette (sRGB). Harmonious warm/natural tones with teal accents.
const WOOD_DARK := Color(0.40, 0.27, 0.18)
const WOOD := Color(0.58, 0.40, 0.25)
const WOOD_LIGHT := Color(0.74, 0.56, 0.36)
const PLASTER := Color(0.96, 0.90, 0.77)
const STONE := Color(0.70, 0.67, 0.62)
const STONE_DARK := Color(0.55, 0.52, 0.49)
const TERRACOTTA := Color(0.80, 0.43, 0.29)
const TEAL := Color(0.34, 0.62, 0.60)
const TEAL_DARK := Color(0.22, 0.45, 0.45)
const MINT := Color(0.86, 0.95, 0.90)
const STRAW := Color(0.90, 0.75, 0.42)
const STRAW_DARK := Color(0.74, 0.58, 0.30)
const SOIL := Color(0.36, 0.25, 0.17)
const LEAF := Color(0.40, 0.62, 0.25)
const LEAF_DARK := Color(0.26, 0.46, 0.20)
const IRON := Color(0.26, 0.25, 0.27)
const WINDOW_GLOW := Color(1.0, 0.78, 0.45, 0.35)


static func mesh_node(parent: Node, kit: MeshKit, mat: Material, node_name := "Mesh", cast_shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = kit.commit(mat)
	if not cast_shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func static_body(parent: Node3D, body_name := "Body") -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = body_name
	b.collision_layer = 1
	b.collision_mask = 0
	parent.add_child(b)
	return b


static func box_collider(body: StaticBody3D, xf: Transform3D, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.transform = xf
	body.add_child(cs)


static func cylinder_collider(body: StaticBody3D, pos: Vector3, radius: float, height: float) -> void:
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = height
	cs.shape = sh
	cs.position = pos + Vector3(0, height * 0.5, 0)
	body.add_child(cs)


static func sphere_collider(body: StaticBody3D, pos: Vector3, radius: float) -> void:
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = radius
	cs.shape = sh
	cs.position = pos
	body.add_child(cs)


static func vary(c: Color, rng: RandomNumberGenerator, amount := 0.06) -> Color:
	var v := rng.randf_range(-amount, amount)
	return Color(clampf(c.r + v, 0, 1), clampf(c.g + v * 0.9, 0, 1), clampf(c.b + v * 0.8, 0, 1), c.a)


## Terracotta flower pot.
static func pot(kit: MeshKit, pos: Vector3, h: float, col := TERRACOTTA) -> void:
	var r := h * 0.55
	kit.add_lathe(MeshKit.xf_at(pos), [Vector2(r * 0.7, 0), Vector2(r * 0.85, h * 0.75), Vector2(r * 1.0, h * 0.8), Vector2(r * 1.02, h), Vector2(r * 0.85, h)], 12, col, Callable(), true, false)
	kit.add_cylinder(MeshKit.xf_at(pos + Vector3(0, h * 0.9, 0)), r * 0.86, r * 0.86, 0.01, 12, SOIL)


## Simple leafy plant (several blobs).
static func leafy(kit: MeshKit, pos: Vector3, size: float, rng: RandomNumberGenerator, col := LEAF) -> void:
	for i in 4:
		var o := Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(0.2, 0.7), rng.randf_range(-0.4, 0.4)) * size
		var s := size * rng.randf_range(0.35, 0.55)
		kit.add_blob(MeshKit.xf_at(pos + o, rng.randf() * TAU), Vector3(s, s * 0.8, s), vary(col, rng), 1, 0.3, rng.randi() % 1000, 0.6)


## Wooden bucket with metal bands.
static func bucket(kit: MeshKit, xf: Transform3D, h := 0.32, with_water := false) -> void:
	var r := h * 0.5
	kit.add_lathe(xf, [Vector2(r * 0.8, 0), Vector2(r, h)], 12, WOOD_LIGHT, Callable(), true, false)
	kit.add_lathe(xf, [Vector2(r * 0.92, h), Vector2(r * 0.76, 0.02)], 12, WOOD, Callable(), false, false)
	kit.add_torus(xf * Transform3D(Basis(), Vector3(0, h * 0.2, 0)), r * 0.86, 0.012, IRON, 14, 4)
	kit.add_torus(xf * Transform3D(Basis(), Vector3(0, h * 0.8, 0)), r * 0.96, 0.012, IRON, 14, 4)
	kit.add_torus(xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, h, 0)), r * 1.0, 0.01, IRON, 12, 4, PI)
	if with_water:
		kit.add_cylinder(xf * Transform3D(Basis(), Vector3(0, h * 0.75, 0)), r * 0.9, r * 0.9, 0.005, 12, Color(0.4, 0.65, 0.72))


## Watering can (body, spout, handle).
static func watering_can(kit: MeshKit, xf: Transform3D, col := TEAL) -> void:
	kit.add_lathe(xf, [Vector2(0.12, 0), Vector2(0.14, 0.04), Vector2(0.14, 0.2), Vector2(0.11, 0.26), Vector2(0.05, 0.28)], 14, col, Callable(), true, true)
	var a := xf * Vector3(0.1, 0.06, 0)
	var b := xf * Vector3(0.34, 0.3, 0)
	kit.add_stick(a, b, 0.025, 0.018, col, 6)
	kit.add_lathe(Transform3D(MeshKit.basis_from_y(b - a), b), [Vector2(0.02, 0), Vector2(0.045, 0.05), Vector2(0.0, 0.055)], 8, col.darkened(0.1))
	kit.add_torus(xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.02, 0.24, 0)), 0.1, 0.014, col.darkened(0.15), 12, 4, PI)


## Wooden crate.
static func crate(kit: MeshKit, xf: Transform3D, s := 0.5) -> void:
	kit.add_box(xf * Transform3D(Basis(), Vector3(0, s * 0.5, 0)), Vector3(s, s, s), WOOD_LIGHT, 0.02)
	for side in [-1.0, 1.0]:
		kit.add_box(xf * Transform3D(Basis(), Vector3(0, s * 0.5, side * s * 0.51)), Vector3(s * 1.02, s * 0.12, 0.03), WOOD, 0.01)
		kit.add_box(xf * Transform3D(Basis(), Vector3(side * s * 0.51, s * 0.5, 0)), Vector3(0.03, s * 0.12, s * 1.02), WOOD, 0.01)
