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
	it.name = "Interactable"
	it.position = offset
	it.radius = reach
	it.action_fn = action
	it.use_fn = use
	it.prompt_height = prompt_h
	parent.add_child(it)
	return it


func _ready() -> void:
	add_to_group("interactables")


func get_action(player: Node) -> String:
	if not enabled or not action_fn.is_valid() or not is_visible_in_tree():
		return ""
	return action_fn.call(player)


func use(player: Node) -> void:
	if use_fn.is_valid():
		use_fn.call(player)
