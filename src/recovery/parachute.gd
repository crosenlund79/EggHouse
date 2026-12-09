class_name Parachute
extends Node3D
## A small striped cloth parachute with strings, used when the egg drifts
## back after a fall and when a new egg is delivered from the sky.

var _canopy: Node3D
var _t := 0.0


static func make(size := 1.0) -> Parachute:
	var p := Parachute.new()
	p.name = "Parachute"
	p._build(size)
	return p


func _build(size: float) -> void:
	_canopy = Node3D.new()
	add_child(_canopy)
	var k := MeshKit.new()
	k.jitter = 0.02
	var r := 1.15 * size
	var h := 1.9 * size
	var cols := [Color(0.95, 0.55, 0.45), Color(0.98, 0.93, 0.82), Color(0.45, 0.72, 0.75), Color(0.98, 0.93, 0.82)]
	k.add_lathe(MeshKit.xf_at(Vector3(0, h, 0)), [Vector2(r, 0.0), Vector2(r * 0.92, 0.28 * size), Vector2(r * 0.65, 0.52 * size), Vector2(0.0, 0.62 * size)], 16, cols[0], func(_t2: float, _y: float, a: float) -> Color:
		return cols[int(floor(a / TAU * 8.0)) % 4], false, true)
	k.add_lathe(MeshKit.xf_at(Vector3(0, h - 0.01, 0)), [Vector2(0.0, 0.5 * size), Vector2(r * 0.6, 0.42 * size), Vector2(r * 0.97, 0.02)], 16, Color(0.9, 0.8, 0.7), Callable(), false, false)
	for i in 8:
		var a := TAU * i / 8.0
		k.add_stick(Vector3(0, 0.15, 0), Vector3(cos(a) * r * 0.97, h, sin(a) * r * 0.97), 0.008 * size + 0.004, 0.008 * size + 0.004, Color(0.9, 0.88, 0.8), 3)
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(Materials.world())
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_canopy.add_child(mi)


func _process(delta: float) -> void:
	_t += delta
	_canopy.rotation = Vector3(sin(_t * 1.3) * 0.08, _t * 0.3, cos(_t * 1.1) * 0.08)
