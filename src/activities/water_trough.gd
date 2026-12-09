class_name WaterTrough
extends Node3D
## A little wooden trough. Filled from the well bucket; the creature drinks
## from it. Level 0..1.

const U := preload("res://src/world/build_util.gd")

var level := 0.6
var _water: MeshInstance3D


func build() -> void:
	var k := MeshKit.new()
	k.jitter = 0.03
	var w := 1.1
	var d := 0.5
	var h := 0.32
	k.add_box(MeshKit.xf_at(Vector3(0, 0.03, 0)), Vector3(w, 0.06, d), U.WOOD_DARK, 0.02)
	for sz in [-1.0, 1.0]:
		k.add_box(MeshKit.xf_at(Vector3(0, h * 0.5, sz * d * 0.5)), Vector3(w, h, 0.06), U.WOOD, 0.02)
	for sx in [-1.0, 1.0]:
		k.add_box(MeshKit.xf_at(Vector3(sx * w * 0.5, h * 0.5, 0)), Vector3(0.06, h, d + 0.04), U.WOOD, 0.02)
		k.add_box(MeshKit.xf_at(Vector3(sx * (w * 0.5 - 0.12), h * 0.5, 0)), Vector3(0.05, h + 0.04, d + 0.1), U.IRON, 0.01)
	U.mesh_node(self, k, Materials.world(), "Trough")
	var body := U.static_body(self)
	U.box_collider(body, MeshKit.xf_at(Vector3(0, h * 0.5, 0)), Vector3(w + 0.04, h, d + 0.04))
	_water = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(w - 0.1, d - 0.1)
	_water.mesh = pm
	_water.material_override = Materials.water()
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_water)
	Interactable.attach(self, Vector3.ZERO, 1.5, _action, _use, 0.9)
	_update_level()


func has_water() -> bool:
	return level > 0.04


## Drinks up to `amount`; returns how much was drunk.
func drink(amount: float) -> float:
	var got := minf(level, amount)
	level -= got
	_update_level()
	return got


func fill(amount: float) -> void:
	level = minf(1.0, level + amount)
	_update_level()


func approach_point(_from: Vector3) -> Vector3:
	return global_position


func _update_level() -> void:
	_water.visible = level > 0.01
	_water.position.y = lerpf(0.08, 0.28, level)


func _action(player: Node) -> String:
	var held: Dictionary = player.held
	if held.get("kind", "") == "bucket" and int(held.get("water", 0)) > 0 and level < 0.95:
		return "Fill the water trough"
	return ""


func _use(player: Node) -> void:
	var held: Dictionary = player.held
	var nh := held.duplicate()
	nh["water"] = int(held.get("water", 0)) - 1
	player.set_held(nh)
	player.play_action("work", 1.0)
	player.play_sound("water_pour")
	fill(Balance.TROUGH_POUR)


# --- network mirror -------------------------------------------------------------
func net_state() -> Dictionary:
	return {"l": Net.q(level, 0.02)}


func net_apply(d: Dictionary) -> void:
	level = float(d.get("l", level))
	_update_level()
