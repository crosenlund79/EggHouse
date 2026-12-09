class_name NavGrid
extends RefCounted
## Walkable-ground grid for the creature, built once from the physics world.
## Two grids: "small" (low fences, beds and bales block) and "large" (only
## tall things such as buildings, trees and the well block, so a grown
## creature can step over a fence). The island edge and the ice pool are
## always blocked, so a creature never wanders off the island.

const L := preload("res://src/world/layout.gd")
const CELL := 0.5
const EXTENT := Vector2(17.5, 14.0)

var small := AStarGrid2D.new()
var large := AStarGrid2D.new()
var built := false


func build(space: PhysicsDirectSpaceState3D) -> void:
	var size := Vector2i(int(EXTENT.x * 2.0 / CELL), int(EXTENT.y * 2.0 / CELL))
	for g: AStarGrid2D in [small, large]:
		g.region = Rect2i(Vector2i.ZERO, size)
		g.cell_size = Vector2.ONE
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		g.update()
	var low := BoxShape3D.new()
	low.size = Vector3(CELL * 0.9, 0.9, CELL * 0.9)
	var tall := BoxShape3D.new()
	tall.size = Vector3(CELL * 0.9, 1.2, CELL * 0.9)
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = 1
	for x in size.x:
		for y in size.y:
			var w := to_world(Vector2i(x, y))
			var edge_block := L.inside_margin(w.x, w.z) < 1.3 or L.ICE_POOL_RECT.grow(0.6).has_point(Vector2(w.x, w.z)) or L.ICE_CHUTE_RECT.grow(0.2).has_point(Vector2(w.x, w.z))
			if edge_block:
				small.set_point_solid(Vector2i(x, y), true)
				large.set_point_solid(Vector2i(x, y), true)
				continue
			var gy := L.height_at(w.x, w.z)
			if space:
				q.shape = low
				q.transform = Transform3D(Basis(), Vector3(w.x, gy + 0.6, w.z))
				if not space.intersect_shape(q, 1).is_empty():
					small.set_point_solid(Vector2i(x, y), true)
				q.shape = tall
				q.transform = Transform3D(Basis(), Vector3(w.x, gy + 2.2, w.z))
				if not space.intersect_shape(q, 1).is_empty():
					large.set_point_solid(Vector2i(x, y), true)
	built = true


func to_cell(p: Vector3) -> Vector2i:
	return Vector2i(int(floor((p.x + EXTENT.x) / CELL)), int(floor((p.z + EXTENT.y) / CELL)))


func to_world(c: Vector2i) -> Vector3:
	return Vector3(c.x * CELL - EXTENT.x + CELL * 0.5, 0.0, c.y * CELL - EXTENT.y + CELL * 0.5)


func grid_for(big: bool) -> AStarGrid2D:
	return large if big else small


func is_walkable(p: Vector3, big := false) -> bool:
	var g := grid_for(big)
	var c := to_cell(p)
	return g.is_in_boundsv(c) and not g.is_point_solid(c)


## Nearest walkable cell centre to p (searches outward a few metres).
func nearest_walkable(p: Vector3, big := false) -> Vector3:
	var g := grid_for(big)
	var c := to_cell(p)
	if g.is_in_boundsv(c) and not g.is_point_solid(c):
		return p
	for r in range(1, 14):
		var best := Vector2i(-1, -1)
		var best_d := INF
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if absi(dx) != r and absi(dy) != r:
					continue
				var cc := c + Vector2i(dx, dy)
				if g.is_in_boundsv(cc) and not g.is_point_solid(cc):
					var d := to_world(cc).distance_squared_to(Vector3(p.x, 0, p.z))
					if d < best_d:
						best_d = d
						best = cc
		if best.x >= 0:
			return to_world(best)
	return Vector3(L.PLAZA.x, 0, L.PLAZA.z)


## World-space waypoints (y = 0) from a to b; empty if unreachable.
func find_path(a: Vector3, b: Vector3, big := false) -> PackedVector3Array:
	var out := PackedVector3Array()
	if not built:
		out.append(b)
		return out
	var g := grid_for(big)
	var ca := to_cell(nearest_walkable(a, big))
	var cb := to_cell(nearest_walkable(b, big))
	var ids := g.get_id_path(ca, cb, true)
	if ids.is_empty():
		return out
	# light smoothing: skip intermediate cells on straight runs
	var prev_dir := Vector2i.ZERO
	for i in ids.size():
		if i > 0 and i < ids.size() - 1:
			var d: Vector2i = ids[i + 1] - ids[i]
			if d == prev_dir:
				continue
			prev_dir = d
		elif i == 0 and ids.size() > 1:
			prev_dir = ids[1] - ids[0]
			continue
		out.append(to_world(ids[i]))
	if is_walkable(b, big):
		if out.size() > 0:
			out[out.size() - 1] = Vector3(b.x, 0, b.z)
	return out


## A random walkable point within radius of centre.
func random_point(rng: RandomNumberGenerator, centre: Vector3, radius: float, big := false) -> Vector3:
	for i in 20:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * radius
		var p := centre + Vector3(cos(a) * r, 0, sin(a) * r)
		if is_walkable(p, big):
			return p
	return nearest_walkable(centre, big)
