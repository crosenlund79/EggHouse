class_name Knockable
extends RigidBody3D
## A light object a mischievous creature (or a rolling egg) can knock over.
## A gardener can set it upright again.

const U := preload("res://src/world/build_util.gd")

var display_name := "flower pot"
var home := Transform3D()
var resolver: AssetResolver
var _snd: AudioStreamPlayer3D


func build(kind: String, pos: Vector3, res: AssetResolver) -> void:
	display_name = kind
	resolver = res
	name = "Knockable_" + kind.replace(" ", "_")
	collision_layer = 128
	collision_mask = 1 | 4 | 64 | 128
	mass = 2.0
	var pm := PhysicsMaterial.new()
	pm.friction = 0.8
	pm.bounce = 0.15
	physics_material_override = pm
	var k := MeshKit.new()
	k.jitter = 0.03
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	match kind:
		"watering can":
			U.watering_can(k, Transform3D(), Color(0.45, 0.62, 0.82))
			sh.radius = 0.18
			sh.height = 0.36
		"milk churn":
			k.add_lathe(Transform3D(), [Vector2(0.15, 0), Vector2(0.17, 0.05), Vector2(0.17, 0.38), Vector2(0.09, 0.5), Vector2(0.08, 0.58), Vector2(0.1, 0.6)], 14, Color(0.78, 0.8, 0.82), Callable(), true, true)
			k.add_torus(MeshKit.xf_at(Vector3(0, 0.25, 0)), 0.172, 0.012, Color(0.5, 0.52, 0.55), 16, 4)
			sh.radius = 0.17
			sh.height = 0.6
		"lantern":
			k.add_box(MeshKit.xf_at(Vector3(0, 0.02, 0)), Vector3(0.22, 0.04, 0.22), U.IRON, 0.01)
			k.add_box(MeshKit.xf_at(Vector3(0, 0.17, 0)), Vector3(0.17, 0.26, 0.17), Color(1.0, 0.86, 0.55), 0.01)
			k.add_lathe(MeshKit.xf_at(Vector3(0, 0.3, 0)), [Vector2(0.15, 0), Vector2(0.0, 0.1)], 4, U.IRON, Callable(), true, false)
			k.add_torus(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.44, 0)), 0.05, 0.01, U.IRON, 10, 4)
			sh.radius = 0.12
			sh.height = 0.42
		_:
			k.add_lathe(Transform3D(), [Vector2(0.11, 0), Vector2(0.15, 0.22), Vector2(0.17, 0.25), Vector2(0.17, 0.29)], 12, U.TERRACOTTA, Callable(), true, false)
			k.add_cylinder(MeshKit.xf_at(Vector3(0, 0.26, 0)), 0.15, 0.15, 0.01, 12, U.SOIL)
			for i in 7:
				var a := TAU * i / 7.0
				k.add_blob(MeshKit.xf_at(Vector3(cos(a) * 0.08, 0.36 + (i % 2) * 0.05, sin(a) * 0.08)), Vector3(0.07, 0.06, 0.07), [Color(0.95, 0.55, 0.65), Color(0.98, 0.85, 0.4), Color(0.4, 0.62, 0.3)][i % 3], 1, 0.2, i)
			sh.radius = 0.16
			sh.height = 0.34
	cs.shape = sh
	cs.position.y = sh.height * 0.5
	add_child(cs)
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, sh.height * 0.4, 0)
	U.mesh_node(self, k, Materials.world(), "Mesh")
	_snd = AudioStreamPlayer3D.new()
	_snd.unit_size = 6.0
	add_child(_snd)
	home = Transform3D(Basis(Vector3.UP, randf() * TAU), pos)
	Interactable.attach(self, Vector3.ZERO, 1.2, _action, _use, 0.8)
	add_to_group("knockables")


func _ready() -> void:
	global_transform = home


func is_upright() -> bool:
	return global_transform.basis.y.dot(Vector3.UP) > 0.75


func knock(dir: Vector3, strength: float) -> void:
	apply_impulse(dir * 2.5 * strength + Vector3(0, 1.2 * strength, 0), Vector3(0, 0.3, 0))
	net_knock_sound()
	NetSync.fx(self, "net_knock_sound")


func net_knock_sound() -> void:
	if resolver:
		_snd.stream = resolver.get_audio("knock_over")
		_snd.play()


func _physics_process(_delta: float) -> void:
	if global_position.y < -3.0 and Net.simulates():
		reset()


func reset() -> void:
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, home)
	global_transform = home
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO


func _action(player: Node) -> String:
	if not is_upright() and player.held.is_empty():
		return "Set the %s upright" % display_name
	return ""


func _use(player: Node) -> void:
	player.play_action("work", 0.6)
	var t := global_transform
	t.basis = home.basis
	t.origin.y = DioramaLayout.height_at(t.origin.x, t.origin.z) + 0.02
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, t)
	global_transform = t
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
