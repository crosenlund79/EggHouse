class_name FeedBowl
extends Node3D
## The creature's food bowl. Holds one serving (raw veg or a meal). Putting
## food here instead of tossing it builds the "eats from the bowl" habit.

signal served(by: Node)

const U := preload("res://src/world/build_util.gd")

var food := {}
var _food_visual: Node3D
var _clink: AudioStreamPlayer3D
var resolver: AssetResolver


func build(res: AssetResolver) -> void:
	resolver = res
	var k := MeshKit.new()
	k.jitter = 0.02
	k.add_lathe(Transform3D(), [Vector2(0.18, 0.0), Vector2(0.3, 0.02), Vector2(0.36, 0.13), Vector2(0.33, 0.15), Vector2(0.27, 0.06), Vector2(0.0, 0.05)], 18, U.TEAL, func(t: float, y: float, _a: float) -> Color:
		return Color(0.96, 0.94, 0.88) if y > 0.12 else U.TEAL, true, false)
	k.add_box(MeshKit.xf_at(Vector3(0, 0.01, 0.48)), Vector3(0.5, 0.02, 0.3), Color(0.85, 0.62, 0.45), 0.01)
	U.mesh_node(self, k, Materials.world(), "Bowl")
	_clink = AudioStreamPlayer3D.new()
	_clink.unit_size = 5.0
	add_child(_clink)
	Interactable.attach(self, Vector3.ZERO, 1.3, _action, _use, 0.8)


func has_food() -> bool:
	return not food.is_empty()


func take_food() -> Dictionary:
	var f := food
	set_food({})
	return f


func set_food(it: Dictionary) -> void:
	food = it.duplicate(true)
	if _food_visual:
		_food_visual.queue_free()
		_food_visual = null
	if not food.is_empty():
		_food_visual = Items.make_visual(food)
		_food_visual.position = Vector3(0, 0.06, 0)
		_food_visual.scale = Vector3.ONE * 0.9
		add_child(_food_visual)


func approach_point(_from: Vector3) -> Vector3:
	return global_position


func _action(player: Node) -> String:
	var held: Dictionary = player.held
	if Items.is_food(held) and food.is_empty():
		return "Put %s in the bowl" % Items.label(held)
	return ""


func _use(player: Node) -> void:
	var held: Dictionary = player.held
	if Items.is_food(held) and food.is_empty():
		var it := held.duplicate(true)
		it.erase("home")
		player.clear_held()
		player.play_action("work", 0.6)
		set_food(it)
		if resolver:
			_clink.stream = resolver.get_audio("bowl_clink")
			_clink.play()
		served.emit(player)


# --- network mirror -------------------------------------------------------------
func net_state() -> Dictionary:
	return {"f": food}


func net_apply(d: Dictionary) -> void:
	var f: Dictionary = d.get("f", {})
	if f != food:
		if not f.is_empty() and resolver:
			_clink.stream = resolver.get_audio("bowl_clink")
			_clink.play()
		set_food(f)
