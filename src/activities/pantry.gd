class_name Pantry
extends Node3D
## A larder shelf beside the hearth for stockpiling vegetables and meals
## (handy while the egg incubates). Food keeps here indefinitely. The food
## prep upgrade makes it roomier.

var resolver: AssetResolver
var items: Array = []
var _shelf: Node3D


static func capacity() -> int:
	return 4 + 3 * Economy.lvl("kitchen")


func build(res: AssetResolver) -> void:
	name = "Pantry"
	resolver = res
	var k := MeshKit.new()
	k.jitter = 0.03
	var wood := Color(0.66, 0.47, 0.32)
	for sx in [-1.0, 1.0]:
		k.add_box(MeshKit.xf_at(Vector3(sx * 0.62, 0.75, 0)), Vector3(0.08, 1.5, 0.5), wood.darkened(0.15), 0.02)
	for y in [0.12, 0.62, 1.12]:
		k.add_box(MeshKit.xf_at(Vector3(0, y, 0)), Vector3(1.3, 0.06, 0.5), wood, 0.02)
	k.add_box(MeshKit.xf_at(Vector3(0, 1.55, -0.05)), Vector3(1.45, 0.1, 0.6), wood.darkened(0.25), 0.03)
	k.add_box(MeshKit.xf_at(Vector3(0, 0.75, -0.24)), Vector3(1.25, 1.45, 0.03), wood.lightened(0.1), 0.0)
	BuildUtil.mesh_node(self, k, Materials.world(), "PantryMesh")
	var body := BuildUtil.static_body(self, "PantryBody")
	BuildUtil.box_collider(body, MeshKit.xf_at(Vector3(0, 0.75, 0)), Vector3(1.4, 1.5, 0.55))
	_shelf = Node3D.new()
	add_child(_shelf)
	var lbl := Label3D.new()
	lbl.text = "Pantry"
	lbl.font_size = 40
	lbl.outline_size = 8
	lbl.modulate = Color(0.45, 0.28, 0.2)
	lbl.outline_modulate = Color(1, 0.96, 0.88)
	lbl.pixel_size = 0.005
	lbl.position = Vector3(0, 1.75, 0.1)
	lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	add_child(lbl)
	Interactable.attach(self, Vector3(0, 0.6, 0.55), 1.4, _action, _use, 1.9)


## Stores food without a gardener (a helpful creature). True if it fit.
func store(it: Dictionary) -> bool:
	if not Items.is_food(it) or items.size() >= capacity():
		return false
	items.append(it.duplicate(true))
	_refresh()
	return true


func _action(player: Node) -> String:
	var held: Dictionary = player.held
	if Items.is_food(held):
		if items.size() >= capacity():
			return "(the pantry is full — %d/%d)" % [items.size(), capacity()]
		return "Store %s in the pantry (%d/%d)" % [Items.label(held), items.size(), capacity()]
	if held.is_empty() and not items.is_empty():
		return "Take %s from the pantry" % Items.label(items[items.size() - 1])
	if held.is_empty():
		return "(the pantry is empty — store spare vegetables and meals here)"
	return ""


func _use(player: Node) -> void:
	var held: Dictionary = player.held
	if Items.is_food(held) and items.size() < capacity():
		items.append(held.duplicate(true))
		player.clear_held()
		player.play_action("work", 0.5)
		player.play_sound("drop", -8.0, 1.2)
		_refresh()
	elif held.is_empty() and not items.is_empty():
		var it: Dictionary = items.pop_back()
		player.take(it)
		_refresh()


func _refresh() -> void:
	for ch in _shelf.get_children():
		ch.queue_free()
	for i in items.size():
		var v := Items.make_visual(items[i])
		var shelf := i / 4
		v.position = Vector3(-0.45 + (i % 4) * 0.3, 0.17 + shelf * 0.5, 0.02)
		v.scale = Vector3.ONE * 0.8
		_shelf.add_child(v)


func to_dict() -> Dictionary:
	return {"items": items.duplicate(true)}


func from_dict(d: Dictionary) -> void:
	items = (d.get("items", []) as Array).duplicate(true)
	_refresh()


func net_state() -> Dictionary:
	return to_dict()


func net_apply(d: Dictionary) -> void:
	from_dict(d)
