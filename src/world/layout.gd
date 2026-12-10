class_name DioramaLayout
extends RefCounted
## Single source of truth for where things are on the homestead and for the
## terrain height field. Everything else (terrain, buildings, props, grass
## scattering, egg safety) queries this so placement stays coherent.

const ISLAND_A := 17.0   # half extent along X
const ISLAND_B := 13.5   # half extent along Z
const ISLAND_N := 4.0    # superellipse exponent
const PATH_WIDTH := 2.5

const PLAZA := Vector3(0.0, 0.0, 1.0)
const PLAZA_RADIUS := 3.0
const COTTAGE := Vector3(-8.5, 0.0, -6.6)
const COTTAGE_SIZE := Vector2(5.4, 4.2)
const GREENHOUSE := Vector3(8.2, 0.0, -6.4)
const GREENHOUSE_SIZE := Vector2(5.4, 4.4)
const WELL := Vector3(-3.4, 0.0, -2.0)
const NEST := Vector3(5.2, 0.0, 6.0)
const NEST_RADIUS := 1.55
const NEST_OPENING_YAW := -2.25  # direction (radians, from +X towards +Z) the gap faces
const GARDEN := Vector3(-10.0, 0.0, 4.8)
const GARDEN_RECT := Rect2(-13.6, 1.6, 7.4, 6.6)  # x, z, w, d
# Ice bath: a sunken stone pool with a gentle chute on its west side.
const ICE_POOL_RECT := Rect2(10.7, 1.6, 2.8, 2.8)
const ICE_CHUTE_RECT := Rect2(8.3, 2.0, 2.4, 2.0)
const ICE_FLOOR := -0.62
const ICE_WATER := -0.2
const EGG_START := Vector3(1.2, 0.0, 1.9)
# Egg handling assistance (Milestone 002). Guides funnel a pushed egg
# through entrances: [entry point, inward direction, capture half-width].
const EGG_GUIDES := [
	[Vector2(8.2, -4.1), Vector2(0.0, -1.0), 1.0],       # greenhouse doors
	[Vector2(4.23, 4.79), Vector2(0.628, 0.778), 1.0],   # nest opening
	[Vector2(8.3, 3.0), Vector2(1.0, 0.0), 1.0],         # ice-bath slipway
]
# Where a released egg settles gently when it stops near a station.
const EGG_REST_SPOTS := [Vector2(8.2, -6.1), Vector2(5.2, 6.0), Vector2(12.1, 3.0)]
const PLAYER_START := Vector3(-0.6, 0.0, 3.4)

# Milestone 002 care stations (x, 0, z).
const BOWL := Vector3(2.55, 0.0, 6.3)
const TROUGH := Vector3(2.4, 0.0, 7.65)
const KITCHEN := Vector3(-11.0, 0.0, -2.9)
const POTTY := Vector3(-3.6, 0.0, 8.7)
const COMPOST := Vector3(-5.0, 0.0, 9.6)
const TOOL_RACK := Vector3(-1.0, 0.0, -3.9)
const BUCKET_HOME := Vector3(-4.75, 0.0, -0.95)
const BALL_HOME := Vector3(2.2, 0.0, -0.4)
const STRAW_STACK := Vector3(7.1, 0.0, 8.2)
const BELL := Vector3(0.0, 0.0, 12.0)
# M003 additions
const EGG_CART := Vector3(3.4, 0.0, 10.8)        # by the gate: buy a new egg
const EGG_CART_YAW := -0.45
const PANTRY := Vector3(-12.9, 0.0, -1.5)        # stockpile food next to the hearth
const UPGRADE_BOARD := Vector3(-5.0, 0.0, -3.8)  # homestead notice board
const SCRAPBOOK := Vector3(-6.5, 0.0, -3.6)      # lectern by the cottage door
const PLAYGROUND := Vector3(12.2, 0.0, -1.0)
const KNOCKABLES := [
	["flower pot", Vector3(-2.5, 0.0, 3.4)],
	["watering can", Vector3(5.6, 0.0, -3.7)],
	["milk churn", Vector3(-6.3, 0.0, -4.4)],
	["flower pot", Vector3(1.9, 0.0, 9.2)],
	["lantern", Vector3(3.7, 0.0, 1.9)],
]
# Kept clear of bushes, rocks and bales: [x, z, radius]
const RESERVED := [
	[2.5, 7.0, 1.3], [-11.0, -2.9, 1.4], [-3.6, 8.7, 1.3], [-5.0, 9.6, 0.8],
	[-1.0, -3.9, 0.9], [7.1, 8.2, 0.8], [2.2, -0.4, 0.5],
	[3.4, 10.8, 1.8], [-12.9, -1.5, 0.9], [-5.0, -3.8, 0.8], [-6.5, -3.6, 0.7], [12.2, -1.0, 2.6],
	# Milestone 004: balloon station, egg shelf, curiosity cabinet and bed
	[1.6, -6.4, 1.9], [-7.6, 0.1, 1.0], [-9.9, -0.7, 1.0], [-4.0, 6.3, 1.5],
]

# Paths as Catmull-Rom control points (x, z). Width per path.
const PATHS := [
	{"pts": [Vector2(-1.2, -0.4), Vector2(-3.2, -1.0), Vector2(-5.6, -3.3), Vector2(-7.4, -3.5), Vector2(-8.5, -4.3)], "w": 2.4},
	{"pts": [Vector2(1.4, -0.4), Vector2(3.0, -2.4), Vector2(5.6, -2.7), Vector2(7.4, -3.5), Vector2(8.2, -4.0)], "w": 2.6},
	{"pts": [Vector2(1.8, 2.6), Vector2(3.0, 3.8), Vector2(4.0, 4.9)], "w": 2.6},
	{"pts": [Vector2(2.6, 1.0), Vector2(4.8, 0.9), Vector2(6.6, 2.5), Vector2(8.6, 3.0)], "w": 2.4},
	{"pts": [Vector2(-2.2, 2.0), Vector2(-3.6, 4.0), Vector2(-5.2, 4.4), Vector2(-6.4, 4.7)], "w": 1.9},
	{"pts": [Vector2(-1.4, -1.6), Vector2(-2.6, -2.0)], "w": 1.6},
	{"pts": [Vector2(0.3, 3.8), Vector2(0.8, 7.2), Vector2(0.2, 10.6), Vector2(0.0, 12.4)], "w": 1.7},
]

const HILLS := [
	Vector4(-13.5, -10.0, 0.9, 4.5),
	Vector4(13.0, -10.5, 0.7, 4.0),
	Vector4(-14.5, 10.0, 0.75, 4.0),
	Vector4(14.5, 9.5, 0.6, 3.6),
	Vector4(2.0, -11.5, 0.45, 3.5),
	Vector4(-4.5, 11.0, 0.35, 3.0),
	Vector4(9.5, 11.5, 0.4, 3.0),
]

# Areas kept flat (x, z, w, d) — structures and stations.
const FLAT_RECTS := [
	Rect2(-11.6, -9.2, 6.2, 5.8),   # cottage + porch
	Rect2(5.1, -9.0, 6.2, 5.6),     # greenhouse
	Rect2(-14.0, 1.2, 8.2, 7.4),    # garden
	Rect2(8.0, 1.2, 6.0, 3.6),      # ice bath
	Rect2(3.0, 3.8, 4.4, 4.4),      # nest
]

static var _noise: FastNoiseLite
static var _edge_noise: FastNoiseLite
static var _path_samples := []
static var _seg_grid := {}
const GRID := 2.0


static func _ensure() -> void:
	if _noise:
		return
	_noise = FastNoiseLite.new()
	_noise.seed = 7
	_noise.frequency = 0.08
	_edge_noise = FastNoiseLite.new()
	_edge_noise.seed = 3
	_edge_noise.frequency = 0.9
	for p in PATHS:
		_path_samples.append({"pts": sample_path(p["pts"], 0.25), "w": p["w"]})
	# spatial hash of path segments for fast distance queries
	for ps in _path_samples:
		var pts: PackedVector2Array = ps["pts"]
		var hw: float = ps["w"] * 0.5
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			var reach := hw + 3.0
			var x0 := int(floor((minf(a.x, b.x) - reach) / GRID))
			var x1 := int(floor((maxf(a.x, b.x) + reach) / GRID))
			var z0 := int(floor((minf(a.y, b.y) - reach) / GRID))
			var z1 := int(floor((maxf(a.y, b.y) + reach) / GRID))
			for gx in range(x0, x1 + 1):
				for gz in range(z0, z1 + 1):
					var key := Vector2i(gx, gz)
					if not _seg_grid.has(key):
						_seg_grid[key] = []
					_seg_grid[key].append([a, b, hw])


static func catmull(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


static func sample_path(pts: Array, step: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := pts.size()
	for i in n - 1:
		var p0: Vector2 = pts[max(i - 1, 0)]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[i + 1]
		var p3: Vector2 = pts[min(i + 2, n - 1)]
		var seg_len := p1.distance_to(p2)
		var steps := maxi(2, int(ceil(seg_len / step)))
		for s in steps:
			out.push_back(catmull(p0, p1, p2, p3, float(s) / steps))
	out.push_back(pts[n - 1])
	return out


static func path_samples() -> Array:
	_ensure()
	return _path_samples


## Island boundary radius in direction angle (radians, from +X towards +Z).
static func edge_radius(angle: float) -> float:
	_ensure()
	var c := absf(cos(angle)) / ISLAND_A
	var s := absf(sin(angle)) / ISLAND_B
	var r := pow(pow(c, ISLAND_N) + pow(s, ISLAND_N), -1.0 / ISLAND_N)
	r += _edge_noise.get_noise_2d(cos(angle) * 3.0, sin(angle) * 3.0) * 0.55
	return r


## Signed distance-like measure: >0 inside the island (metres to edge, radial).
static func inside_margin(x: float, z: float) -> float:
	var ang := atan2(z, x)
	return edge_radius(ang) - Vector2(x, z).length()


## Distance from (x, z) to the nearest path centreline, minus half its width.
static func path_distance(x: float, z: float) -> float:
	_ensure()
	var best := 3.0
	var p := Vector2(x, z)
	var cell: Array = _seg_grid.get(Vector2i(int(floor(x / GRID)), int(floor(z / GRID))), [])
	for seg in cell:
		var d := _seg_dist(p, seg[0], seg[1]) - float(seg[2])
		if d < best:
			best = d
	best = minf(best, p.distance_to(Vector2(PLAZA.x, PLAZA.z)) - PLAZA_RADIUS)
	return best


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func _rect_dist(x: float, z: float, r: Rect2) -> float:
	var dx := maxf(maxf(r.position.x - x, x - r.end.x), 0.0)
	var dz := maxf(maxf(r.position.y - z, z - r.end.y), 0.0)
	return sqrt(dx * dx + dz * dz)


static func _in_rect(x: float, z: float, r: Rect2) -> bool:
	return x >= r.position.x and x <= r.end.x and z >= r.position.y and z <= r.end.y


## Terrain height at (x, z). Keeps paths and stations flat; adds soft hills
## at the corners, the nest's shallow dish and the ice-bath pit.
static func height_at(x: float, z: float) -> float:
	_ensure()
	var h := _noise.get_noise_2d(x, z) * 0.09
	for hill: Vector4 in HILLS:
		var d := Vector2(x - hill.x, z - hill.y).length()
		if d < hill.w:
			var t := 1.0 - d / hill.w
			h += hill.z * t * t * (3.0 - 2.0 * t)
	# flatten structures and paths
	var flat := 0.0
	for r in FLAT_RECTS:
		flat = maxf(flat, 1.0 - clampf(_rect_dist(x, z, r) / 1.6, 0.0, 1.0))
	var pd := path_distance(x, z)
	flat = maxf(flat, 1.0 - clampf((pd - 0.2) / 1.4, 0.0, 1.0))
	h = lerpf(h, 0.0, flat)
	# rounded lip near the edge
	var m := inside_margin(x, z)
	if m < 1.2:
		h -= (1.0 - clampf(m / 1.2, 0.0, 1.0)) * 0.12
	# nest dish
	var nd := Vector2(x - NEST.x, z - NEST.z).length()
	if nd < NEST_RADIUS:
		var t2 := nd / NEST_RADIUS
		h -= 0.14 * (1.0 - t2 * t2)
	# ice-bath pit (hidden under the stone basin, below its colliders)
	var pool := ICE_POOL_RECT.grow(0.15)
	if _in_rect(x, z, pool):
		h = ICE_FLOOR - 0.35
	var chute := ICE_CHUTE_RECT
	if _in_rect(x, z, chute.grow(0.1)):
		var t3 := clampf((x - chute.position.x) / chute.size.x, 0.0, 1.0)
		h = minf(h, lerpf(-0.05, ICE_FLOOR, t3) - 0.3)
	return h


## Ramp surface height of the ice-bath chute (used by its collider/mesh).
static func chute_height(x: float) -> float:
	var t := clampf((x - ICE_CHUTE_RECT.position.x) / ICE_CHUTE_RECT.size.x, 0.0, 1.0)
	return lerpf(0.0, ICE_FLOOR, t)


## True if a prop of radius r may be placed at (x, z) without blocking paths
## or structures.
static func is_free(x: float, z: float, r := 0.4) -> bool:
	if inside_margin(x, z) < r + 0.5:
		return false
	if path_distance(x, z) < r + 0.15:
		return false
	for rect in FLAT_RECTS:
		if _rect_dist(x, z, rect) < r:
			return false
	if Vector2(x - WELL.x, z - WELL.z).length() < 1.4 + r:
		return false
	for rs in RESERVED:
		if Vector2(x - rs[0], z - rs[1]).length() < rs[2] + r:
			return false
	return true
