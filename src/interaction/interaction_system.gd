class_name InteractionSystem
extends Node3D
## Picks, for each gardener, the best interactable in reach and shows its
## prompt ("[E] Harvest a carrot") with a soft highlight ring. Works for any
## number of gardeners: each one gets its own focus, prompt and ring.
## Prompts in brackets "(...)" are hints only and do nothing when used.

const L := preload("res://src/world/layout.gd")

var players: Array = []
var key_label := "E"
var prompts_visible := true
var _focus := {}       # player -> Interactable
var _labels := {}      # player -> Label3D
var _rings := {}       # player -> MeshInstance3D
var _t := 0.0


func add_player(p: Node3D) -> void:
	players.append(p)
	var lbl := Label3D.new()
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.fixed_size = true
	lbl.pixel_size = 0.0008
	lbl.font_size = 30
	lbl.outline_size = 10
	lbl.modulate = Color(1, 0.98, 0.92)
	lbl.outline_modulate = Color(0.22, 0.16, 0.14, 0.9)
	lbl.render_priority = 10
	lbl.visible = false
	add_child(lbl)
	_labels[p] = lbl
	var ring := MeshInstance3D.new()
	var k := MeshKit.new()
	k.jitter = 0.0
	k.add_torus(Transform3D(), 0.5, 0.035, Color(1.0, 0.9, 0.55), 28, 5)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1, 1, 1, 0.75)
	ring.mesh = k.commit(mat)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visible = false
	add_child(ring)
	_rings[p] = ring


func focus_of(p: Node3D) -> Interactable:
	var f: Interactable = _focus.get(p, null)
	return f if is_instance_valid(f) else null


## The action the gardener would perform right now ("" if none).
func current_action(p: Node3D) -> String:
	var f := focus_of(p)
	return f.get_action(p) if f else ""


func interact(p: Node3D) -> bool:
	if p.busy():
		return false
	var f := focus_of(p)
	if f == null:
		return false
	var a := f.get_action(p)
	if a == "" or a.begins_with("("):
		return false
	p.face_towards(f.global_position)
	f.use(p)
	return true


func _process(delta: float) -> void:
	_t += delta
	var all := get_tree().get_nodes_in_group("interactables")
	for p in players:
		var best: Interactable = null
		var best_score := INF
		var best_action := ""
		if not p.busy() and not p.recovery.is_busy():
			var pp: Vector3 = p.global_position
			var fwd: Vector3 = p.facing()
			for it: Interactable in all:
				if it.get_parent() == p:
					continue
				var to := it.global_position - pp
				to.y = 0
				var d := to.length()
				if d > it.radius:
					continue
				if absf(it.global_position.y - pp.y) > 3.5 and not (it.get_parent() is Creature):
					continue
				var a := it.get_action(p)
				if a == "":
					continue
				var facing_bonus := fwd.dot(to.normalized()) * 0.45 if d > 0.05 else 0.45
				var score := d / maxf(it.radius, 0.1) - facing_bonus - it.priority * 0.3 + (0.6 if a.begins_with("(") else 0.0)
				if score < best_score:
					best_score = score
					best = it
					best_action = a
		_focus[p] = best
		var lbl: Label3D = _labels[p]
		var ring: MeshInstance3D = _rings[p]
		if best and prompts_visible:
			lbl.visible = true
			var hint := best_action.begins_with("(")
			lbl.text = best_action if hint else "[%s]  %s" % [key_label, best_action]
			lbl.modulate = Color(0.92, 0.92, 0.9, 0.85) if hint else Color(1, 0.98, 0.92)
			lbl.global_position = best.global_position + Vector3(0, best.prompt_height + sin(_t * 3.0) * 0.03, 0)
			ring.visible = not hint
			var base := best.get_parent() as Node3D
			var rp := best.global_position
			var r := clampf(best.radius * 0.35, 0.35, 1.6)
			if base is Creature:
				r = (base as Creature).radius() + 0.25
				rp = base.global_position
			ring.global_position = Vector3(rp.x, L.height_at(rp.x, rp.z) + 0.06, rp.z)
			var pulse := 1.0 + sin(_t * 4.0) * 0.06
			ring.scale = Vector3(r * 2.0 * pulse, 1.0, r * 2.0 * pulse)
		else:
			lbl.visible = false
			ring.visible = false
