class_name Interactable
extends Node3D
## Something a gardener can use with the interact key. Owners plug in two
## callables, so stations stay small and the rules live with the station:
##   action_fn(player) -> String   the prompt ("" = nothing to do right now)
##   use_fn(player)                performs it
## All interactables are in the "interactables" group; InteractionSystem
## picks the best one per gardener (works for any number of gardeners).

var radius := 1.5
## Height of the prompt above this node.
var prompt_height := 1.4
var action_fn: Callable
var use_fn: Callable
var enabled := true
## Higher wins when several are in reach.
var priority := 0.0


static func attach(parent: Node3D, offset: Vector3, reach: float, action: Callable, use: Callable, prompt_h := 1.4) -> Interactable:
	var it := Interactable.new()
	# readable, deterministic names ("Interactable", "Interactable2" ...)
	var n := 1
	while parent.has_node(NodePath("Interactable" if n == 1 else "Interactable%d" % n)):
		n += 1
	it.name = "Interactable" if n == 1 else "Interactable%d" % n
	it.position = offset
	it.radius = reach
	it.action_fn = action
	it.use_fn = use
	it.prompt_height = prompt_h
	parent.add_child(it)
	# statically built interactables get a stable network id; dynamic
	# owners (egg, creature, dropped items) are addressed via their own id
	if not parent.has_meta("net_dynamic"):
		NetSync.reg(it, NetSync.static_id("i"))
	return it


func _ready() -> void:
	add_to_group("interactables")


func get_action(player: Node) -> String:
	if not enabled or not action_fn.is_valid() or not is_visible_in_tree():
		return ""
	# something already taken this frame can't be taken again (LAN races)
	if is_queued_for_deletion() or get_parent().is_queued_for_deletion():
		return ""
	return action_fn.call(player)


func use(player: Node) -> void:
	if use_fn.is_valid():
		use_fn.call(player)
