class_name Pickup
extends RigidBody3D
## A carryable item lying in the world (dropped items, the toy ball, the
## tools on their rack). Picked up with the interact key. Items that fall
## off the island or get lost return to their home spot.

signal picked(by: Node)

const L := preload("res://src/world/layout.gd")

var item := {}
var home := Vector3.ZERO
var interactable: Interactable
var resolver: AssetResolver
var _visual: Node3D
var _bounce: AudioStreamPlayer3D
var _last_bounce := 0.0


static func spawn(parent: Node, it: Dictionary, pos: Vector3, res: AssetResolver, home_pos := Vector3.INF) -> Pickup:
	var p := Pickup.new()
	p.item = it.duplicate(true)
	p.resolver = res
	p.home = pos if home_pos == Vector3.INF else home_pos
	parent.add_child(p)
	p.global_position = pos
	NetSync.spawned(p, "pickup", {"item": p.item, "pos": pos, "home": p.home})
	return p


func _init() -> void:
	set_meta("net_dynamic", true)
	collision_layer = 128
	collision_mask = 1 | 4 | 64 | 128
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 2


func _ready() -> void:
	name = "Pickup_" + str(item.get("kind", "item"))
	var is_ball: bool = item.get("kind", "") == "ball"
	mass = 1.2 if is_ball else 2.5
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.6 if is_ball else 0.1
	pm.friction = 0.6 if is_ball else 0.9
	physics_material_override = pm
	angular_damp = 1.5 if is_ball else 3.0
	linear_damp = 0.4 if is_ball else 1.0
	_visual = Items.make_visual(item)
	add_child(_visual)
	var cs := CollisionShape3D.new()
	if is_ball:
		add_to_group("balls")
		var sh := SphereShape3D.new()
		sh.radius = 0.18
		cs.shape = sh
	else:
		var sh := BoxShape3D.new()
		sh.size = Vector3(0.32, 0.2, 0.32)
		cs.shape = sh
		cs.position = Vector3(0, 0.1, 0)
	add_child(cs)
	_bounce = AudioStreamPlayer3D.new()
	_bounce.unit_size = 4.0
	add_child(_bounce)
	body_entered.connect(_on_hit)
	interactable = Interactable.attach(self, Vector3.ZERO, 1.2, _action, _use, 0.9)
	interactable.top_level = false
	GraphicsProfile.apply_subtree(self)


func _action(player: Node) -> String:
	if player.held.is_empty():
		return "Pick up " + Items.label(item)
	return ""


func _use(player: Node) -> void:
	if player.take(item):
		picked.emit(player)
		queue_free()


func _on_hit(_b: Node) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	if linear_velocity.length() > 1.2 and t - _last_bounce > 0.15 and resolver:
		_last_bounce = t
		_bounce.stream = resolver.get_audio("ball_bounce" if item.get("kind", "") == "ball" else "drop")
		_bounce.volume_db = linear_to_db(clampf(linear_velocity.length() / 6.0, 0.2, 1.0))
		_bounce.play()
		NetSync.fx(self, "net_bounce", [_bounce.volume_db])


func net_bounce(db: float) -> void:
	if resolver:
		_bounce.stream = resolver.get_audio("ball_bounce" if item.get("kind", "") == "ball" else "drop")
		_bounce.volume_db = db
		_bounce.play()


func _physics_process(_delta: float) -> void:
	if Net.is_client():
		return
	var p := global_position
	if p.y < -4.0 or (p.y < -0.9 and L.inside_margin(p.x, p.z) < 0.5):
		# lost over the edge: tools are lost for a while (the tinker can
		# fetch them); food is simply gone
		var home_node := get_parent().get_parent() if get_parent() else null
		if home_node and home_node.has_method("lose_tool"):
			if item.get("kind", "") in ["bucket", "brush", "scoop", "ball"]:
				home_node.lose_tool(item)
			queue_free()
			return
		PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, Transform3D(Basis(), home + Vector3(0, 0.6, 0)))
		global_position = home + Vector3(0, 0.6, 0)
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
