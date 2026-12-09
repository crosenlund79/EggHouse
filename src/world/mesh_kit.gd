class_name MeshKit
extends RefCounted
## Small procedural modelling kit used to build every handcrafted-looking
## shape in the diorama. Geometry is accumulated with vertex colours
## (sRGB, alpha = wind-sway weight) and committed to an ArrayMesh.

var verts := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uvs := PackedVector2Array()
var indices := PackedInt32Array()

## Per-vertex colour jitter, gives a hand-painted, non-uniform feel.
var jitter := 0.06


static func hash3(p: Vector3) -> float:
	var h := sin(p.x * 12.9898 + p.y * 78.233 + p.z * 37.719) * 43758.5453
	return h - floor(h)


func _jit(c: Color, p: Vector3) -> Color:
	if jitter <= 0.0:
		return c
	var j := (hash3(p * 3.1) - 0.5) * 2.0 * jitter
	return Color(clampf(c.r + j, 0, 1), clampf(c.g + j, 0, 1), clampf(c.b + j * 0.8, 0, 1), c.a)


func _add_vertex(p: Vector3, n: Vector3, c: Color, uv := Vector2.ZERO) -> int:
	verts.push_back(p)
	normals.push_back(n)
	colors.push_back(c)
	uvs.push_back(uv)
	return verts.size() - 1


func is_empty() -> bool:
	return verts.is_empty()


## Flat triangle (counter-clockwise when seen from the front).
func add_tri(xf: Transform3D, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var pa := xf * a
	var pb := xf * b
	var pc := xf * c
	var n := (pc - pa).cross(pb - pa).normalized()
	var i := verts.size()
	_add_vertex(pa, n, _jit(col, pa))
	_add_vertex(pb, n, _jit(col, pb))
	_add_vertex(pc, n, _jit(col, pc))
	indices.append_array([i, i + 1, i + 2])


func add_quad(xf: Transform3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	add_tri(xf, a, b, c, col)
	add_tri(xf, a, c, d, col)


## Rounded / bevelled box centred on the transform origin.
func add_box(xf: Transform3D, size: Vector3, col: Color, bevel := 0.04) -> void:
	var h := size * 0.5
	var b: float = min(bevel, h.x * 0.95, h.y * 0.95, h.z * 0.95)
	var inner := h - Vector3(b, b, b)
	var coords := func(e: float) -> Array:
		if b <= 0.0001:
			return [-e, e]
		return [-e, -e + b * 0.35, -e + b, e - b, e - b * 0.35, e]
	var cx: Array = coords.call(h.x)
	var cy: Array = coords.call(h.y)
	var cz: Array = coords.call(h.z)
	var nb := xf.basis.inverse().transposed()
	# faces: normal axis, u axis, v axis
	var faces := [
		[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)],
		[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)],
		[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)],
	]
	for f in faces:
		var fn: Vector3 = f[0]
		var fu: Vector3 = f[1]
		var fv: Vector3 = f[2]
		var ucoords: Array = cx if absf(fu.x) > 0.5 else (cy if absf(fu.y) > 0.5 else cz)
		var vcoords: Array = cx if absf(fv.x) > 0.5 else (cy if absf(fv.y) > 0.5 else cz)
		var ncoord: float = absf(fn.x) * h.x + absf(fn.y) * h.y + absf(fn.z) * h.z
		var base := verts.size()
		var nu := ucoords.size()
		var nv := vcoords.size()
		for j in nv:
			for i in nu:
				var p: Vector3 = fn * ncoord + fu * float(ucoords[i]) + fv * float(vcoords[j])
				var q := p.clamp(-inner, inner)
				var d := p - q
				var n := fn
				if d.length() > 0.00001:
					n = d.normalized()
					p = q + n * b
				var wp := xf * p
				_add_vertex(wp, (nb * n).normalized(), _jit(col, wp))
		for j in nv - 1:
			for i in nu - 1:
				var a := base + j * nu + i
				indices.append_array([a, a + nu + 1, a + 1, a, a + nu, a + nu + 1])


## Surface of revolution around local Y. profile: Array of Vector2(radius, y)
## from bottom to top. Optional colour callable(t: float, y: float) -> Color.
func add_lathe(xf: Transform3D, profile: Array, segs: int, col: Color, color_fn := Callable(), cap_bottom := false, cap_top := false, uv_scale := Vector2.ONE) -> void:
	var nb := xf.basis.inverse().transposed()
	var rows := profile.size()
	var base := verts.size()
	# compute 2D normals along profile
	var pn: Array[Vector2] = []
	for k in rows:
		var prev: Vector2 = profile[max(k - 1, 0)]
		var next: Vector2 = profile[min(k + 1, rows - 1)]
		var tng := (next - prev).normalized()
		pn.append(Vector2(tng.y, -tng.x))  # outward
	for k in rows:
		var pr: Vector2 = profile[k]
		var t := float(k) / float(max(rows - 1, 1))
		for s in segs + 1:
			var a := TAU * float(s) / float(segs)
			var dir := Vector3(cos(a), 0, sin(a))
			var p := dir * pr.x + Vector3(0, pr.y, 0)
			var n := (dir * pn[k].x + Vector3(0, pn[k].y, 0)).normalized()
			var wp := xf * p
			var c := col
			if color_fn.is_valid():
				c = color_fn.call(t, pr.y, a)
			_add_vertex(wp, (nb * n).normalized(), _jit(c, wp), Vector2(float(s) / segs * uv_scale.x, (1.0 - t) * uv_scale.y))
	for k in rows - 1:
		for s in segs:
			var a := base + k * (segs + 1) + s
			var b2 := a + segs + 1
			indices.append_array([a, a + 1, b2, a + 1, b2 + 1, b2])
	if cap_bottom:
		_cap(xf, nb, profile[0], segs, col, -1.0)
	if cap_top:
		_cap(xf, nb, profile[rows - 1], segs, col, 1.0)


func _cap(xf: Transform3D, nb: Basis, pr: Vector2, segs: int, col: Color, side: float) -> void:
	var n := (nb * Vector3(0, side, 0)).normalized()
	var c := _add_vertex(xf * Vector3(0, pr.y, 0), n, col)
	var first := verts.size()
	for s in segs + 1:
		var a := TAU * float(s) / float(segs)
		var wp := xf * Vector3(cos(a) * pr.x, pr.y, sin(a) * pr.x)
		_add_vertex(wp, n, _jit(col, wp))
	for s in segs:
		if side > 0:
			indices.append_array([c, first + s, first + s + 1])
		else:
			indices.append_array([c, first + s + 1, first + s])


func add_cylinder(xf: Transform3D, r_bottom: float, r_top: float, height: float, segs: int, col: Color, caps := true) -> void:
	add_lathe(xf, [Vector2(r_bottom, 0), Vector2(r_top, height)], segs, col, Callable(), caps, caps)


## Tapered, slightly bent branch/stick from a to b.
func add_stick(a: Vector3, b: Vector3, r0: float, r1: float, col: Color, segs := 6) -> void:
	var dir := b - a
	var length := dir.length()
	if length < 0.0001:
		return
	var y := dir / length
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	var xf := Transform3D(Basis(x, y, z), a)
	add_lathe(xf, [Vector2(r0, 0), Vector2(lerpf(r0, r1, 0.5), length * 0.5), Vector2(r1, length)], segs, col, Callable(), false, true)


## Noise-displaced icosphere ("blob") with smooth normals. Great for foliage,
## rocks, straw piles, clouds and soft organic shapes.
func add_blob(xf: Transform3D, radius: Vector3, col: Color, subdiv := 2, noise_amp := 0.12, seed_v := 0, sway := 0.0, flatten_bottom := 0.0, color_fn := Callable()) -> void:
	var ico := _icosphere(subdiv)
	var pts: PackedVector3Array = ico[0]
	var tris: PackedInt32Array = ico[1]
	var noise := FastNoiseLite.new()
	noise.seed = seed_v
	noise.frequency = 1.6
	var disp := PackedVector3Array()
	disp.resize(pts.size())
	for i in pts.size():
		var p := pts[i]
		var n := noise.get_noise_3dv(p * 1.3 + Vector3(seed_v, 0, 0)) * noise_amp
		var q := p * (1.0 + n)
		q = q * radius
		if flatten_bottom > 0.0 and q.y < -radius.y * (1.0 - flatten_bottom):
			q.y = lerpf(q.y, -radius.y * (1.0 - flatten_bottom), 0.85)
		disp[i] = q
	var acc := PackedVector3Array()
	acc.resize(pts.size())
	for t in range(0, tris.size(), 3):
		var a := disp[tris[t]]
		var b := disp[tris[t + 1]]
		var c := disp[tris[t + 2]]
		var fnrm := (c - a).cross(b - a)
		acc[tris[t]] += fnrm
		acc[tris[t + 1]] += fnrm
		acc[tris[t + 2]] += fnrm
	var nb := xf.basis.inverse().transposed()
	var base := verts.size()
	for i in disp.size():
		var wp := xf * disp[i]
		var c := col
		if color_fn.is_valid():
			c = color_fn.call(disp[i] / radius, wp)
		c.a = sway * clampf(0.5 + disp[i].y / radius.y * 0.5, 0.2, 1.0) if sway > 0.0 else c.a
		_add_vertex(wp, (nb * acc[i]).normalized(), _jit(c, wp))
	for t in tris.size():
		indices.push_back(base + tris[t])


static var _ico_cache := {}

static func _icosphere(subdiv: int) -> Array:
	if _ico_cache.has(subdiv):
		return _ico_cache[subdiv]
	var t := (1.0 + sqrt(5.0)) / 2.0
	var pts: Array[Vector3] = [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	for i in pts.size():
		pts[i] = pts[i].normalized()
	var faces := [
		[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11],
		[1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
		[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for _s in subdiv:
		var mid := {}
		var nf := []
		for f in faces:
			var m := []
			for e in 3:
				var a: int = f[e]
				var b: int = f[(e + 1) % 3]
				var key := Vector2i(min(a, b), max(a, b))
				if not mid.has(key):
					pts.append(((pts[a] + pts[b]) * 0.5).normalized())
					mid[key] = pts.size() - 1
				m.append(mid[key])
			nf.append([f[0], m[0], m[2]])
			nf.append([f[1], m[1], m[0]])
			nf.append([f[2], m[2], m[1]])
			nf.append([m[0], m[1], m[2]])
		faces = nf
	var pv := PackedVector3Array(pts)
	var iv := PackedInt32Array()
	for f in faces:
		# winding: ensure outward-facing CCW for Godot (front = clockwise in Godot's convention)
		iv.append_array([f[0], f[2], f[1]])
	_ico_cache[subdiv] = [pv, iv]
	return _ico_cache[subdiv]


## Torus segment around local Y (used for handles, rims, rope coils).
func add_torus(xf: Transform3D, major: float, minor: float, col: Color, segs := 16, rsegs := 6, arc := TAU) -> void:
	var nb := xf.basis.inverse().transposed()
	var base := verts.size()
	for s in segs + 1:
		var a := arc * float(s) / float(segs)
		var dir := Vector3(cos(a), 0, sin(a))
		for r in rsegs + 1:
			var b := TAU * float(r) / float(rsegs)
			var n := dir * cos(b) + Vector3(0, sin(b), 0)
			var p := dir * major + n * minor
			var wp := xf * p
			_add_vertex(wp, (nb * n).normalized(), _jit(col, wp))
	for s in segs:
		for r in rsegs:
			var a := base + s * (rsegs + 1) + r
			var b := a + rsegs + 1
			indices.append_array([a, b, a + 1, a + 1, b, b + 1])


func append_mesh_data(other: MeshKit) -> void:
	var off := verts.size()
	verts.append_array(other.verts)
	normals.append_array(other.normals)
	colors.append_array(other.colors)
	uvs.append_array(other.uvs)
	for i in other.indices:
		indices.push_back(i + off)


func commit(mat: Material = null) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if verts.is_empty():
		return mesh
	for i in normals.size():
		var n := normals[i]
		if not n.is_finite() or n.length_squared() < 0.0001:
			normals[i] = Vector3.UP
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_COLOR] = colors
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if mat:
		mesh.surface_set_material(0, mat)
	return mesh


## Triangle soup for trimesh collision.
func faces() -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in indices:
		out.push_back(verts[i])
	return out


static func basis_from_y(y: Vector3) -> Basis:
	y = y.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, y, x.cross(y))


static func xf_at(pos: Vector3, yaw := 0.0, scl := Vector3.ONE, tilt := Vector3.ZERO) -> Transform3D:
	var b := Basis.from_euler(Vector3(tilt.x, yaw, tilt.z)).scaled(scl)
	return Transform3D(b, pos)
