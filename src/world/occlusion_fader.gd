class_name OcclusionFader
extends Node
## Dithers away registered scenery (roofs, canopies, walls) while it sits
## between the camera and the things the player cares about (gardener, egg),
## so buildings and vegetation never hide the gameplay.

var camera: Camera3D
var focus_nodes: Array[Node3D] = []
var _entries := []


## centre/radius describe a bounding sphere in world space. min_fade keeps a
## faint silhouette (0 = vanish fully when occluding).
func register(geom: GeometryInstance3D, center: Vector3, radius: float, max_fade := 0.85) -> void:
	_entries.append({"g": geom, "c": center, "r": radius, "f": 0.0, "max": max_fade})


## Forgets scenery that no longer exists (an expedition destination).
func prune() -> void:
	_entries = _entries.filter(func(e: Dictionary) -> bool:
		return is_instance_valid(e["g"]) and not (e["g"] as Node).is_queued_for_deletion())


func _process(delta: float) -> void:
	if not camera:
		return
	var cam := camera.global_position
	for e in _entries:
		if not is_instance_valid(e["g"]):
			continue
		var target := 0.0
		for n in focus_nodes:
			if not is_instance_valid(n):
				continue
			var p := n.global_position + Vector3(0, 0.6, 0)
			var c: Vector3 = e["c"]
			var seg := p - cam
			var t := clampf((c - cam).dot(seg) / seg.length_squared(), 0.0, 1.0)
			if t >= 0.98:
				continue
			var d := (cam + seg * t).distance_to(c)
			var r: float = e["r"]
			if d < r:
				target = maxf(target, clampf((r - d) / (r * 0.35), 0.0, 1.0))
		var f: float = e["f"]
		f = move_toward(f, target * float(e["max"]), delta * 2.5)
		if absf(f - float(e["f"])) > 0.0001:
			e["f"] = f
			var g: GeometryInstance3D = e["g"]
			g.set_instance_shader_parameter("fade", f)
