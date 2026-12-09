class_name Icons
extends RefCounted
## Small flat icons drawn procedurally at startup (no image files needed),
## shared by the HUD and the creature's emote bubbles. Each shape is an
## anti-aliased signed-distance drawing on a 96x96 image.

const SIZE := 96
static var _cache := {}

const INK := Color(0.27, 0.2, 0.17)


static func get_icon(icon_name: String) -> Texture2D:
	if _cache.has(icon_name):
		return _cache[icon_name]
	var shapes := _shapes(icon_name)
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var col := Color(0, 0, 0, 0)
			for sx in 2:
				for sy in 2:
					var p := Vector2((x + 0.25 + sx * 0.5) / SIZE, (y + 0.25 + sy * 0.5) / SIZE)
					col += _sample(shapes, p) * 0.25
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_cache[icon_name] = tex
	return tex


## Composites shapes back-to-front: outline first, then fill.
static func _sample(shapes: Array, p: Vector2) -> Color:
	var out := Color(0, 0, 0, 0)
	for s in shapes:
		var d: float = _sdf(s, p)
		var ow: float = s.get("outline", 0.035)
		if ow > 0.0 and d < ow:
			out = _over(out, Color(INK, 1.0))
		if d < 0.0:
			out = _over(out, s["col"])
	return out


static func _over(dst: Color, src: Color) -> Color:
	var a := src.a + dst.a * (1.0 - src.a)
	if a <= 0.0:
		return Color(0, 0, 0, 0)
	var c := (Color(src.r, src.g, src.b) * src.a + Color(dst.r, dst.g, dst.b) * dst.a * (1.0 - src.a)) / a
	return Color(c.r, c.g, c.b, a)


static func _sdf(s: Dictionary, p: Vector2) -> float:
	match s["t"]:
		"circle":
			return p.distance_to(s["c"]) - s["r"]
		"ring":
			if s.get("lower", false) and p.y < s["c"].y + 0.03:
				return 1.0
			return absf(p.distance_to(s["c"]) - s["r"]) - s["w"]
		"line":
			var a: Vector2 = s["a"]
			var b: Vector2 = s["b"]
			var pa := p - a
			var ba := b - a
			var h := clampf(pa.dot(ba) / ba.dot(ba), 0.0, 1.0)
			return (pa - ba * h).length() - s["w"]
		"box":
			var c0: Vector2 = s["c"]
			var h0: Vector2 = s["h"]
			var q := (p - c0).abs() - h0
			return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - s.get("round", 0.0)
		"heart":
			# exact heart SDF (after Inigo Quilez); tip at the bottom
			var c: Vector2 = s["c"]
			var r: float = s["r"] * 1.6
			var q := (p - c) / r
			q = Vector2(absf(q.x), -q.y + 0.5)
			var d := 0.0
			if q.y + q.x > 1.0:
				d = (q - Vector2(0.25, 0.75)).length() - sqrt(2.0) / 4.0
			else:
				var m := maxf(q.x + q.y, 0.0) * 0.5
				d = sqrt(minf((q - Vector2(0.0, 1.0)).length_squared(), (q - Vector2(m, m)).length_squared())) * signf(q.x - q.y)
			return d * r
		"drop":
			var c: Vector2 = s["c"]
			var r: float = s["r"]
			var q := p - c
			var circ := q.distance_to(Vector2(0, r * 0.35)) - r * 0.65
			var tri := maxf(absf(q.x) * 0.9 + (q.y - (-r)) * 0.45 - r * 0.55, -(q.y + r))
			return minf(circ, maxf(tri, q.y - r * 0.4))
		"crescent":
			return maxf(p.distance_to(s["c"]) - s["r"], -(p.distance_to(s["c"] + s["off"]) - s["r"] * 0.85))
		"star":
			var c: Vector2 = s["c"]
			var q := p - c
			var ang := atan2(q.y, q.x)
			var k := 0.5 + 0.5 * cos(ang * 4.0)
			return q.length() - lerpf(s["r"] * 0.38, s["r"], pow(k, 3.0))
	return 1.0


static func _shapes(n: String) -> Array:
	var C := Vector2(0.5, 0.5)
	match n:
		"heart", "happy_heart":
			return [{"t": "heart", "c": C + Vector2(0, 0.04), "r": 0.38, "col": Color(0.96, 0.38, 0.5)}]
		"trust":
			return [{"t": "heart", "c": C + Vector2(0, 0.06), "r": 0.38, "col": Color(0.98, 0.72, 0.35)},
				{"t": "line", "a": Vector2(0.38, 0.5), "b": Vector2(0.62, 0.5), "w": 0.035, "col": Color(1, 1, 1), "outline": 0.0}]
		"drop", "thirst":
			return [{"t": "drop", "c": C + Vector2(0, 0.02), "r": 0.34, "col": Color(0.4, 0.7, 0.95)}]
		"tear":
			return [{"t": "drop", "c": C, "r": 0.3, "col": Color(0.55, 0.8, 1.0)}]
		"hunger", "food":
			return [{"t": "circle", "c": Vector2(0.5, 0.48), "r": 0.32, "col": Color(0.85, 0.62, 0.38)},
				{"t": "box", "c": Vector2(0.5, 0.33), "h": Vector2(0.4, 0.17), "col": Color(0, 0, 0, 0), "outline": 0.0},
				{"t": "circle", "c": Vector2(0.4, 0.42), "r": 0.08, "col": Color(0.95, 0.52, 0.2)},
				{"t": "circle", "c": Vector2(0.58, 0.4), "r": 0.08, "col": Color(0.5, 0.8, 0.4)}]
		"rest", "sleep":
			return [{"t": "crescent", "c": C, "r": 0.34, "off": Vector2(0.16, -0.1), "col": Color(0.98, 0.85, 0.45)}]
		"clean":
			return [{"t": "circle", "c": Vector2(0.4, 0.58), "r": 0.2, "col": Color(0.75, 0.9, 1.0)},
				{"t": "circle", "c": Vector2(0.64, 0.42), "r": 0.14, "col": Color(0.8, 0.93, 1.0)},
				{"t": "circle", "c": Vector2(0.45, 0.27), "r": 0.09, "col": Color(0.85, 0.95, 1.0)}]
		"happy":
			return [{"t": "circle", "c": C, "r": 0.36, "col": Color(1.0, 0.85, 0.35)},
				{"t": "circle", "c": Vector2(0.38, 0.42), "r": 0.04, "col": INK, "outline": 0.0},
				{"t": "circle", "c": Vector2(0.62, 0.42), "r": 0.04, "col": INK, "outline": 0.0},
				{"t": "ring", "c": Vector2(0.5, 0.5), "r": 0.17, "w": 0.025, "col": INK, "outline": 0.0, "lower": true}]
		"sad":
			return [{"t": "circle", "c": C, "r": 0.36, "col": Color(0.62, 0.72, 0.9)},
				{"t": "circle", "c": Vector2(0.38, 0.45), "r": 0.04, "col": INK, "outline": 0.0},
				{"t": "circle", "c": Vector2(0.62, 0.45), "r": 0.04, "col": INK, "outline": 0.0},
				{"t": "line", "a": Vector2(0.38, 0.68), "b": Vector2(0.62, 0.64), "w": 0.025, "col": INK, "outline": 0.0}]
		"note":
			return [{"t": "circle", "c": Vector2(0.4, 0.68), "r": 0.13, "col": Color(0.6, 0.5, 0.95)},
				{"t": "line", "a": Vector2(0.52, 0.68), "b": Vector2(0.52, 0.2), "w": 0.04, "col": Color(0.6, 0.5, 0.95)},
				{"t": "line", "a": Vector2(0.52, 0.2), "b": Vector2(0.72, 0.3), "w": 0.05, "col": Color(0.6, 0.5, 0.95)}]
		"sparkle", "star":
			return [{"t": "star", "c": C, "r": 0.42, "col": Color(1.0, 0.88, 0.35)}]
		"cloud":
			return [{"t": "circle", "c": Vector2(0.35, 0.55), "r": 0.18, "col": Color(0.62, 0.65, 0.72)},
				{"t": "circle", "c": Vector2(0.55, 0.45), "r": 0.22, "col": Color(0.62, 0.65, 0.72)},
				{"t": "circle", "c": Vector2(0.7, 0.58), "r": 0.15, "col": Color(0.62, 0.65, 0.72)},
				{"t": "line", "a": Vector2(0.4, 0.78), "b": Vector2(0.36, 0.9), "w": 0.025, "col": Color(0.45, 0.65, 0.95)},
				{"t": "line", "a": Vector2(0.6, 0.78), "b": Vector2(0.56, 0.9), "w": 0.025, "col": Color(0.45, 0.65, 0.95)}]
		"egg":
			return [{"t": "circle", "c": Vector2(0.5, 0.56), "r": 0.3, "col": Color(0.97, 0.93, 0.85)},
				{"t": "circle", "c": Vector2(0.5, 0.4), "r": 0.24, "col": Color(0.97, 0.93, 0.85), "outline": 0.0},
				{"t": "circle", "c": Vector2(0.42, 0.5), "r": 0.06, "col": Color(0.6, 0.75, 0.85), "outline": 0.0},
				{"t": "circle", "c": Vector2(0.6, 0.62), "r": 0.05, "col": Color(0.75, 0.6, 0.9), "outline": 0.0}]
		"nutrition":
			return [{"t": "line", "a": Vector2(0.3, 0.75), "b": Vector2(0.62, 0.35), "w": 0.09, "col": Color(0.95, 0.52, 0.2)},
				{"t": "line", "a": Vector2(0.62, 0.35), "b": Vector2(0.75, 0.18), "w": 0.03, "col": Color(0.4, 0.7, 0.3)},
				{"t": "line", "a": Vector2(0.62, 0.35), "b": Vector2(0.8, 0.32), "w": 0.03, "col": Color(0.4, 0.7, 0.3)}]
		"comfort":
			return [{"t": "box", "c": Vector2(0.5, 0.56), "h": Vector2(0.3, 0.16), "round": 0.08, "col": Color(0.85, 0.62, 0.9)},
				{"t": "heart", "c": Vector2(0.5, 0.3), "r": 0.14, "col": Color(0.96, 0.4, 0.5)}]
		"dropping":
			return [{"t": "circle", "c": Vector2(0.5, 0.66), "r": 0.22, "col": Color(0.5, 0.36, 0.25)},
				{"t": "circle", "c": Vector2(0.5, 0.46), "r": 0.15, "col": Color(0.5, 0.36, 0.25)},
				{"t": "circle", "c": Vector2(0.5, 0.31), "r": 0.08, "col": Color(0.5, 0.36, 0.25)}]
	return [{"t": "circle", "c": C, "r": 0.3, "col": Color(1, 1, 1)}]
