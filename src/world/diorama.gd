class_name Diorama
extends Node3D
## Builds the whole homestead and exposes the care-station zones.

const L := preload("res://src/world/layout.gd")

var zones: Array[TemperatureZone] = []
var ice_bath: IceBath
var nest: Nest
var greenhouse_zone: TemperatureZone
var cottage: Node3D
var greenhouse: Node3D
var well: Node3D


var fader: OcclusionFader


func build(fader_: OcclusionFader) -> void:
	fader = fader_
	name = "Diorama"
	var terrain := DioramaTerrain.new()
	terrain.name = "Terrain"
	add_child(terrain)
	terrain.build()
	cottage = Buildings.cottage(fader)
	add_child(cottage)
	greenhouse = Buildings.greenhouse(fader)
	add_child(greenhouse)
	well = Buildings.well(fader)
	add_child(well)
	greenhouse_zone = TemperatureZone.make_box("Greenhouse", EggTemperature.Kind.HEAT, Vector3(L.GREENHOUSE_SIZE.x - 0.3, 2.4, L.GREENHOUSE_SIZE.y - 0.2), L.GREENHOUSE + Vector3(0, 1.2, 0))
	greenhouse_zone.target_temperature = 38.0
	greenhouse_zone.rate = 0.045
	add_child(greenhouse_zone)
	nest = Nest.new()
	add_child(nest)
	nest.build(fader)
	ice_bath = IceBath.new()
	add_child(ice_bath)
	ice_bath.build()
	zones = [greenhouse_zone, nest.zone, ice_bath.zone]
	Garden.build(self)
	Vegetation.build(self, fader)
	Props.build(self, fader)
	var life := AmbientLife.new()
	add_child(life)
	life.build(cottage.get_meta("chimney_top"), well.get_meta("swing"), greenhouse.get_meta("stove_light"))
