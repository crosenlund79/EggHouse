class_name Dropping
extends Node3D
## A little (or, later, not so little) present. Scoop it up and put it on
## the compost or a garden bed. Droppings on the potty patch don't count as
## mess and compost themselves after a while.

signal cleaned(by: Node)

var in_potty := false
var age := 0.0
var size := 1.0


func build(s: float, potty: bool) -> void:
	size = s
	in_potty = potty
	set_meta("net_dynamic", true)
	var k := MeshKit.new()
	k.jitter = 0.04
	var col := Color(0.45, 0.32, 0.2)
	for i in 3:
		var r := 0.12 - i * 0.03
		k.add_blob(MeshKit.xf_at(Vector3(0, 0.05 + i * 0.06, 0)), Vector3(r, r * 0.6, r), col.darkened(i * 0.05), 1, 0.15, i)
	k.add_blob(MeshKit.xf_at(Vector3(0.0, 0.2, 0.0)), Vector3(0.03, 0.04, 0.03), col.darkened(0.1), 0, 0.0)
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(Materials.world())
	mi.scale = Vector3.ONE * s
	add_child(mi)
	# three little stink lines, gently wavering
	var lbl := Label3D.new()
	lbl.text = "~ ~"
	lbl.font_size = 40
	lbl.modulate = Color(0.55, 0.65, 0.35, 0.7)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0, 0.35 * s + 0.15, 0)
	lbl.pixel_size = 0.004 * maxf(1.0, s * 0.6)
	lbl.name = "Stink"
	add_child(lbl)
	Interactable.attach(self, Vector3.ZERO, 1.0 + s * 0.2, _action, _use, 0.6 + s * 0.3)
	add_to_group("droppings")


func _process(delta: float) -> void:
	age += Balance.scaled(delta)
	var lbl := get_node_or_null("Stink") as Label3D
	if lbl:
		lbl.position.x = sin(age * 2.0) * 0.04
	if in_potty and age > 150.0 and Net.simulates():
		queue_free()


func _action(player: Node) -> String:
	var held: Dictionary = player.held
	if held.get("kind", "") == "scoop" and not held.get("full", false):
		return "Scoop it up"
	if held.is_empty():
		return "(fetch the scoop from the tool rack)"
	return ""


func _use(player: Node) -> void:
	var held: Dictionary = player.held
	if held.get("kind", "") == "scoop" and not held.get("full", false):
		var nh := held.duplicate()
		nh["full"] = true
		player.set_held(nh)
		player.play_action("work", 0.8)
		player.play_sound("scoop")
		cleaned.emit(player)
		queue_free()
