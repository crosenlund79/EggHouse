class_name TemperatureZone
extends Area3D
## A care-station volume. The egg collects the zones it overlaps and feeds
## their descriptors to its EggTemperature model.

@export var kind: EggTemperature.Kind = EggTemperature.Kind.HEAT
@export var display_name := "Station"
@export var target_temperature := 18.0
@export var rate := 0.04
## For INSULATE zones: multiplier applied to the exchange rate.
@export var insulation_factor := 0.12


func _init() -> void:
	collision_layer = 8
	collision_mask = 4
	monitorable = false


func descriptor() -> Dictionary:
	return {"kind": kind, "target": target_temperature, "rate": rate, "factor": insulation_factor, "name": display_name}


static func make_box(zone_name: String, kind_v: EggTemperature.Kind, size: Vector3, pos: Vector3) -> TemperatureZone:
	var z := TemperatureZone.new()
	z.name = zone_name.replace(" ", "")
	z.display_name = zone_name
	z.kind = kind_v
	z.position = pos
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	z.add_child(cs)
	return z
