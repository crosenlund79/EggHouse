class_name DestTerrain
extends RefCounted
## Height field and walkable shape of one expedition destination: a
## floating miniature island like the homestead, with its own outline,
## paths, hills, ponds and reserved spots. While an expedition is under way
## `current` points at it, so fall recovery, footsteps and the camera use
## this island instead of the homestead layout.

static var current: DestTerrain

const GRID := 2.0

var a := 16.0
var b := 13.0
var n := 3.0
var hill := 0.5
var edge_amp := 0.7
var paths: Array = []      # {"pts": Array[Vector2] (control points), "w": float}
var hills: Array = []      # Vector4(x, z, height, radius)
var ponds: Array = []      # Vector4(x, z, depth, radius); water surface at WATER_Y
var flats: Array = []      # Vector3(x, z, radius): kept level for buildings
var reserved: Array = []   # Vector3(x, z, radius): kept clear of scattered props
var _noise := FastNoiseLite.new()
var _edge := FastNoiseLite.new()
var _samples: Array = []
var _grid := {}

const WATER_Y := -0.16


func setup(t: Dictionary) -> void:
	a = float(t.get("a", a))
	b = float(t.get("b", b))
	n = float(t.get("n", n))
	hill = float(t.get("hill", hill))
	edge_amp = float(t.get("edge", edge_amp))
	_noise.seed = int(t.get("seed", 1))
	_noise.frequency = 0.07
	_edge.seed = int(t.get("seed", 1)) + 7
	_edge.frequency = 0.9


## Call after paths were added: samples them for fast distance queries.
func finalize() -> void:
	_samples.clear()
	_grid.clear()
	for p: Dictionary in paths:
		var pts: PackedVector2Array = DioramaLayout.sample_path(p["pts"], 0.3)
		_samples.append({"pts": pts, "w": float(p["w"])})
		for i in pts.size() - 1:
			var sa: Vector2 = pts[i]
			var sb: Vector2 = pts[i + 1]
			var hw := float(p["w"]) * 0.5
			var lo := Vector2i(int(floor((minf(sa.x, sb.x) - hw - 3.0) / GRID)), int(floor((minf(sa.y, sb.y) - hw - 3.0) / GRID)))
			var hi := Vector2i(int(floor((maxf(sa.x, sb.x) + hw + 3.0) / GRID)), int(floor((maxf(sa.y, sb.y) + hw + 3.0) / GRID)))
			for gx in range(lo.x, hi.x + 1):
				for gz in range(lo.y, hi.y + 1):
					var key := Vector2i(gx, gz)
					if not _grid.has(key):
						_grid[key] = []
					_grid[key].append([sa, sb, hw])


func edge_radius(angle: float) -> float:
	var c := absf(cos(angle)) / a
	var s := absf(sin(angle)) / b
	var r := pow(pow(c, n) + pow(s, n), -1.0 / n)
	return r + _edge.get_noise_2d(cos(angle) * 3.0, sin(angle) * 3.0) * edge_amp


func inside_margin(x: float, z: float) -> float:
	return edge_radius(atan2(z, x)) - Vector2(x, z).length()


func path_distance(x: float, z: float) -> float:
	var best := 3.0
	var p := Vector2(x, z)
	for seg: Array in _grid.get(Vector2i(int(floor(x / GRID)), int(floor(z / GRID))), []):
		var sa: Vector2 = seg[0]
		var ab: Vector2 = seg[1] - sa
		var t := clampf((p - sa).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var d := p.distance_to(sa + ab * t) - float(seg[2])
		best = minf(best, d)
	return best


func pond_at(x: float, z: float) -> int:
	for i in ponds.size():
		var pd: Vector4 = ponds[i]
		if Vector2(x - pd.x, z - pd.y).length() < pd.w:
			return i
	return -1


func height_at(x: float, z: float) -> float:
	var h := _noise.get_noise_2d(x, z) * 0.35 * hill
	for hl: Vector4 in hills:
		var d := Vector2(x - hl.x, z - hl.y).length()
		if d < hl.w:
			var t := 1.0 - d / hl.w
			h += hl.z * t * t * (3.0 - 2.0 * t)
	var flat := 0.0
	for f: Vector3 in flats:
		var d := Vector2(x - f.x, z - f.y).length()
		flat = maxf(flat, 1.0 - clampf((d - f.z) / 1.4, 0.0, 1.0))
	var pd := path_distance(x, z)
	flat = maxf(flat, (1.0 - clampf((pd - 0.2) / 1.4, 0.0, 1.0)) * 0.85)
	h = lerpf(h, 0.0, flat)
	for pn: Vector4 in ponds:
		var d := Vector2(x - pn.x, z - pn.y).length()
		if d < pn.w + 0.8:
			var t := clampf(d / pn.w, 0.0, 1.0)
			var bowl := pn.z * (1.0 - t * t)
			h = lerpf(h, 0.0, clampf(1.0 - (d - pn.w) / 0.8, 0.0, 1.0)) - (bowl if d < pn.w else 0.0)
	var m := inside_margin(x, z)
	if m < 1.2:
		h -= (1.0 - clampf(m / 1.2, 0.0, 1.0)) * 0.12
	return h


func reserve(x: float, z: float, r: float) -> void:
	reserved.append(Vector3(x, z, r))


## A prop of radius r may stand here without blocking paths or buildings.
func is_free(x: float, z: float, r := 0.4) -> bool:
	if inside_margin(x, z) < r + 0.5:
		return false
	if path_distance(x, z) < r + 0.15:
		return false
	for f: Vector3 in reserved:
		if Vector2(x - f.x, z - f.y).length() < f.z + r:
			return false
	for f: Vector3 in flats:
		if Vector2(x - f.x, z - f.y).length() < f.z + r:
			return false
	for pn: Vector4 in ponds:
		if Vector2(x - pn.x, z - pn.y).length() < pn.w + r + 0.2:
			return false
	return true


# --- fall recovery on this island ---------------------------------------------------
func is_fall_position(p: Vector3) -> bool:
	return p.y < -1.4 and inside_margin(p.x, p.z) < 0.8


func is_safe_ground(p: Vector3) -> bool:
	if inside_margin(p.x, p.z) < 1.6 or p.y < -0.3:
		return false
	return pond_at(p.x, p.z) < 0


func safe_spot(near: Vector3, avoid_bodies: Array = []) -> Vector3:
	var best := Vector3.ZERO
	var best_d := INF
	for ps: Dictionary in _samples:
		for q: Vector2 in ps["pts"]:
			if inside_margin(q.x, q.y) < 2.5 or pond_at(q.x, q.y) >= 0:
				continue
			var d := Vector2(near.x, near.z).distance_to(q)
			for body in avoid_bodies:
				if is_instance_valid(body) and Vector2(body.global_position.x, body.global_position.z).distance_to(q) < 1.6:
					d += 50.0
			if d < best_d:
				best_d = d
				best = Vector3(q.x, 0, q.y)
	best.y = height_at(best.x, best.z)
	return best
