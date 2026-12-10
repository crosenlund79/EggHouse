class_name GardenPlot
extends Node3D
## One raised bed: sow -> water -> grow -> harvest. Plants only grow while
## the soil is moist; a scoop of droppings fertilises the bed so the next
## crop grows faster. Harvested vegetables are food (raw or cooked).

signal harvested(veg: String)

const U := preload("res://src/world/build_util.gd")
enum Stage { EMPTY, GROWING, RIPE }

var kind := "carrot"
var size := Vector2(2.6, 1.2)
var stage := Stage.EMPTY
var growth := 0.0
var moisture := 0.0
var fertile := false
var yield_left := 0
var _shown := -1
var _crops: MeshInstance3D
var _wet: MeshInstance3D
var _wet_mat: StandardMaterial3D
var _rng := RandomNumberGenerator.new()
## Weather: growth multiplier (sunny days help a little).
static var rain_boost := 1.0


func setup(bed_kind: String, bed_size: Vector2) -> void:
	kind = bed_kind
	size = bed_size
	_rng.seed = hash(kind)
	_crops = MeshInstance3D.new()
	add_child(_crops)
	var wet := BoxMesh.new()
	wet.size = Vector3(size.x - 0.12, 0.01, size.y - 0.12)
	_wet_mat = StandardMaterial3D.new()
	_wet_mat.albedo_color = Color(0.16, 0.1, 0.06, 0.0)
	_wet_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_wet_mat.roughness = 0.35
	wet.material = _wet_mat
	_wet = MeshInstance3D.new()
	_wet.mesh = wet
	_wet.position.y = 0.335
	_wet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_wet)
	var it := Interactable.attach(self, Vector3(0, 0.3, 0), maxf(size.x, size.y) * 0.5 + 0.9, _action, _use, 1.1)
	it.priority = 0.5


func ripe_count() -> int:
	return yield_left if stage == Stage.RIPE else 0


## A creature helps itself. Returns the vegetable or "".
func steal() -> String:
	if stage != Stage.RIPE or yield_left <= 0:
		return ""
	_take_one()
	return kind


## A poorly-mannered creature digs in the bed: the crop is set back
## (bigger creatures dig deeper). True if there was anything to dig up.
func dig_up(depth: float) -> bool:
	if stage != Stage.GROWING or growth < 0.12:
		return false
	growth = maxf(0.0, growth - depth)
	_refresh(true)
	return true


func needs_water() -> bool:
	return stage == Stage.GROWING and moisture <= 0.05


func status() -> String:
	match stage:
		Stage.EMPTY:
			return "empty"
		Stage.GROWING:
			return "thirsty" if needs_water() else "growing"
	return "ripe"


func set_state(s: int, g := 0.0, wet := 0.0, ripe_yield := 0) -> void:
	stage = s
	growth = g
	moisture = wet
	yield_left = ripe_yield if s == Stage.RIPE else 0
	_refresh(true)


func _process(delta: float) -> void:
	var sim := Balance.scaled(delta) if Net.simulates() else 0.0
	if stage == Stage.GROWING and sim > 0.0:
		if Economy.lvl("watering") >= 2:
			moisture = minf(1.0, moisture + sim / 240.0)  # rain barrel sprinklers
		if moisture > 0.0:
			growth += sim / Balance.PLOT_GROW_SECONDS * (Balance.FERTILIZER_BOOST if fertile else 1.0) * (1.0 + 0.25 * Economy.lvl("garden")) * rain_boost * (1.2 if "garden_trowel" in Collection.fitted else 1.0)
			moisture = maxf(0.0, moisture - sim / Balance.PLOT_DRY_SECONDS)
		if growth >= 1.0:
			growth = 1.0
			stage = Stage.RIPE
			yield_left = Balance.PLOT_YIELD + Economy.lvl("garden") + (1 if fertile else 0)
			fertile = false
	_wet_mat.albedo_color.a = moisture * 0.45
	_refresh(false)


func _refresh(force: bool) -> void:
	var q := 0
	match stage:
		Stage.EMPTY:
			q = 0
		Stage.GROWING:
			q = 1 + int(clampf(growth, 0.0, 0.999) * 4.0) + (10 if needs_water() else 0)
		Stage.RIPE:
			q = 20 + yield_left
	if q == _shown and not force:
		return
	_shown = q
	var plants := MeshKit.new()
	var k := MeshKit.new()
	if stage != Stage.EMPTY:
		var g := 1.0 if stage == Stage.RIPE else clampf(growth, 0.05, 0.95) * 0.85
		var cols := int(size.x / 0.42)
		var shown := cols * 2
		if stage == Stage.RIPE:
			shown = int(ceil(float(cols * 2) * float(yield_left) / float(Balance.PLOT_YIELD + 1)))
		_rng.seed = hash(kind)
		var n := 0
		for row in 2:
			for i in cols:
				var p := Vector3(-size.x * 0.5 + (i + 0.5) * size.x / cols, 0.34, -0.27 + row * 0.54)
				n += 1
				if n > shown:
					continue
				var crop := "sprout" if g < 0.25 and stage != Stage.RIPE else kind
				Garden._crop(plants, k, crop, p, g, _rng)
	if needs_water():
		for i in plants.colors.size():
			plants.colors[i] = plants.colors[i].lerp(Color(0.62, 0.58, 0.3, plants.colors[i].a), 0.45)
	if plants.is_empty() and k.is_empty():
		_crops.mesh = null
		return
	var mesh := plants.commit(Materials.foliage())
	if not k.is_empty():
		var extra := k.commit(Materials.world())
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, extra.surface_get_arrays(0))
		mesh.surface_set_material(mesh.get_surface_count() - 1, Materials.world())
	_crops.mesh = mesh


func _take_one() -> void:
	yield_left -= 1
	if yield_left <= 0:
		stage = Stage.EMPTY
		growth = 0.0
	_refresh(true)


func _action(player: Node) -> String:
	var held: Dictionary = player.held
	var veg := Items.label({"kind": "veg", "veg": kind})
	match stage:
		Stage.EMPTY:
			if held.is_empty():
				return "Sow %s seeds" % veg
		Stage.GROWING:
			if held.get("kind", "") == "bucket" and int(held.get("water", 0)) > 0 and moisture < 0.8:
				return "Water the %ss" % veg
			if held.get("kind", "") == "scoop" and held.get("full", false) and not fertile:
				return "Fertilise the %s bed" % veg
		Stage.RIPE:
			if held.is_empty():
				return "Harvest a %s" % veg
	return ""


func _use(player: Node) -> void:
	var held: Dictionary = player.held
	match stage:
		Stage.EMPTY:
			if held.is_empty():
				stage = Stage.GROWING
				growth = 0.0
				player.play_action("work", 1.2)
				player.play_sound("dig", 2.0)
				_refresh(true)
		Stage.GROWING:
			if held.get("kind", "") == "bucket" and int(held.get("water", 0)) > 0:
				moisture = 1.0
				var nh := held.duplicate()
				nh["water"] = int(held["water"]) - 1
				player.set_held(nh)
				player.play_action("work", 1.0)
				player.play_sound("water_pour")
				_refresh(true)
			elif held.get("kind", "") == "scoop" and held.get("full", false):
				fertile = true
				player.set_held({"kind": "scoop", "full": false, "home": held.get("home", Vector3.ZERO)})
				player.play_action("work", 1.0)
				player.play_sound("scoop")
				player.play_sound("plant_grow", -4.0)
		Stage.RIPE:
			if held.is_empty() and player.take({"kind": "veg", "veg": kind}):
				player.play_action("work", 0.6)
				player.play_sound("harvest_pop")
				harvested.emit(kind)
				_take_one()


# --- network mirror -------------------------------------------------------------
func net_state() -> Dictionary:
	return {"s": stage, "g": Net.q(growth, 0.02), "m": Net.q(moisture, 0.05), "f": fertile, "y": yield_left, "k": kind}


func net_apply(d: Dictionary) -> void:
	kind = str(d.get("k", kind))
	stage = int(d.get("s", stage)) as Stage
	growth = float(d.get("g", growth))
	moisture = float(d.get("m", moisture))
	fertile = bool(d.get("f", fertile))
	yield_left = int(d.get("y", yield_left))
	_refresh(true)
