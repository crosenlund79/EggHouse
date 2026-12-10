class_name ExpeditionProps
extends Node3D
## Milestone 004 additions to the homestead, all small and physical:
##   * the balloon station: plan an expedition on the map and fly off
##   * the egg shelf: dormant eggs from expeditions wait here until chosen
##   * the curiosity cabinet: finds on display; fit improvements, share
##     toys and treats with the creature
##   * a curiosity bed for exotic seeds
##   * decor from expeditions set out around the homestead
## Built on every machine like the rest of the homestead (stable ids); the
## host performs the actions.

signal map_requested(by: Node)
signal shelf_requested(by: Node)

const L := preload("res://src/world/layout.gd")
const STATION := Vector3(1.6, 0.0, -6.4)
const SHELF := Vector3(-7.6, 0.0, 0.1)
const CABINET := Vector3(-9.9, 0.0, -0.7)
const BED := Vector3(-4.0, 0.0, 6.3)
const DECOR_SPOTS := [
	Vector3(-2.9, 0, 2.2), Vector3(3.0, 0, 3.8), Vector3(-6.6, 0, -1.4), Vector3(5.6, 0, -1.2),
	Vector3(-1.6, 0, 6.4), Vector3(6.8, 0, 3.2), Vector3(-3.4, 0, -5.6), Vector3(4.8, 0, -4.6),
]
## Station improvements made from expedition finds (one each, permanent).
const IMPROVEMENTS := {
	"nest_crystal": {"name": "Geode nest charm", "needs": {"geode": 1}, "effect": "Eggs feel cosier in the straw nest."},
	"amber_lamp": {"name": "Amber egg lamp", "needs": {"amber": 2}, "effect": "Eggs get hungry more slowly."},
	"garden_trowel": {"name": "Golden trowel", "needs": {"golden_trowel": 1}, "effect": "Garden beds grow faster."},
	"kettle_hearth": {"name": "Copper kettle", "needs": {"copper_kettle": 1}, "effect": "Treats shared at the cabinet cheer the creature twice as much."},
}

var expo: Expedition
var life: LifeCycle
var resolver: AssetResolver
var bed: ExoticBed
var station_balloon: Balloon
var _shelf_eggs: Node3D
var _cabinet_items: Node3D
var _decor: Node3D
var _shown_key := ""
var _toy_cool := 0.0


func build(e: Expedition, lc: LifeCycle, res: AssetResolver, fader: OcclusionFader) -> void:
	name = "ExpeditionProps"
	expo = e
	life = lc
	resolver = res
	_build_station(fader)
	_build_shelf()
	_build_cabinet()
	bed = ExoticBed.new()
	bed.name = "CuriosityBed"
	bed.collection = expo.collection
	bed.position = _ground(BED)
	add_child(bed)
	bed.setup("sunroot", Vector2(1.8, 1.0))
	var frame := MeshKit.new()
	for sz in [-1.0, 1.0]:
		frame.add_box(MeshKit.xf_at(Vector3(0, 0.18, sz * 0.55)), Vector3(2.0, 0.3, 0.12), Color(0.62, 0.45, 0.6), 0.03)
		frame.add_box(MeshKit.xf_at(Vector3(sz * 0.95, 0.18, 0)), Vector3(0.12, 0.3, 1.1), Color(0.62, 0.45, 0.6), 0.03)
	frame.add_box(MeshKit.xf_at(Vector3(0, 0.3, 0)), Vector3(1.85, 0.06, 1.0), Color(0.36, 0.25, 0.18), 0.02)
	for i in 6:
		frame.add_blob(MeshKit.xf_at(Vector3(-0.9 + i * 0.36, 0.38, 0.62)), Vector3.ONE * 0.035, Color(0.95, 0.8, 0.4).lerp(Color(0.7, 0.85, 1.0), i / 5.0), 0, 0.0)
	BuildUtil.mesh_node(bed, frame, Materials.world(), "Frame")
	_label(bed, "Curiosity bed", Vector3(0, 0.75, 0.7))
	_decor = Node3D.new()
	_decor.name = "Decor"
	add_child(_decor)
	expo.changed.connect(refresh)
	refresh()


func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, L.height_at(p.x, p.z), p.z)


func _label(parent: Node3D, text: String, pos: Vector3) -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = 40
	lbl.outline_size = 8
	lbl.modulate = Color(0.45, 0.28, 0.2)
	lbl.outline_modulate = Color(1, 0.96, 0.88)
	lbl.pixel_size = 0.005
	lbl.position = pos
	lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	parent.add_child(lbl)


# --- balloon station ---------------------------------------------------------------------------
func _build_station(fader: OcclusionFader) -> void:
	var root := Node3D.new()
	root.name = "BalloonStation"
	root.position = _ground(STATION)
	add_child(root)
	var k := MeshKit.new()
	k.add_cylinder(MeshKit.xf_at(Vector3(0, 0.05, 0)), 1.5, 1.5, 0.14, 22, BuildUtil.WOOD_LIGHT)
	for i in 12:
		var a := TAU * i / 12.0
		k.add_stick(Vector3(cos(a) * 1.45, 0.14, sin(a) * 1.45), Vector3(cos(a + 0.52) * 1.45, 0.14, sin(a + 0.52) * 1.45), 0.035, 0.035, BuildUtil.WOOD_DARK, 4)
	# mooring posts with ropes up to the balloon
	for a in [0.6, 2.5, 4.2]:
		var p := Vector3(cos(a) * 1.35, 0.0, sin(a) * 1.35)
		k.add_cylinder(MeshKit.xf_at(p), 0.07, 0.06, 0.7, 8, BuildUtil.WOOD_DARK)
		k.add_stick(p + Vector3(0, 0.65, 0), Vector3(cos(a) * 0.45, 1.55, sin(a) * 0.45), 0.012, 0.012, Color(0.85, 0.78, 0.6), 3)
	# map signpost
	k.add_cylinder(MeshKit.xf_at(Vector3(1.2, 0, 1.0)), 0.05, 0.05, 1.3, 6, BuildUtil.WOOD_DARK)
	k.add_box(MeshKit.xf_at(Vector3(1.2, 1.15, 1.04), -0.5), Vector3(0.7, 0.45, 0.05), Color(0.95, 0.88, 0.7), 0.02)
	k.add_box(MeshKit.xf_at(Vector3(1.2, 1.15, 1.07), -0.5), Vector3(0.5, 0.3, 0.01), Color(0.55, 0.72, 0.6), 0.0)
	BuildUtil.mesh_node(root, k, Materials.world(), "StationMesh")
	var body := BuildUtil.static_body(root, "StationBody")
	BuildUtil.cylinder_collider(body, Vector3(1.2, 0, 1.0), 0.08, 1.3)
	station_balloon = Balloon.new()
	station_balloon.name = "StationBalloon"
	root.add_child(station_balloon)
	station_balloon.build(0.6, 0.8, resolver)
	station_balloon.position = Vector3(0, 0.12, 0)
	if fader and station_balloon.envelope:
		for c in station_balloon.envelope.get_children():
			if c is MeshInstance3D:
				fader.register(c, root.position + station_balloon.envelope.position, station_balloon.envelope_radius * 1.1)
	_label(root, "Balloon station", Vector3(1.2, 1.7, 1.0))
	expo.home_landing = root.position + Vector3(0, 0, 2.2)
	Interactable.attach(root, Vector3(0.6, 0, 1.2), 1.9, _station_action, _station_use, 2.0)


func _station_action(_p: Node) -> String:
	var why := expo.travel_block_reason()
	if why != "":
		return "(%s)" % why
	return "Plan an expedition (map)"


func _station_use(p: Node) -> void:
	map_requested.emit(p)


# --- egg shelf --------------------------------------------------------------------------------
func _build_shelf() -> void:
	var root := Node3D.new()
	root.name = "EggShelf"
	root.position = _ground(SHELF)
	root.rotation.y = 0.3
	add_child(root)
	var k := MeshKit.new()
	var wood := Color(0.62, 0.44, 0.3)
	for sx in [-1.0, 1.0]:
		k.add_box(MeshKit.xf_at(Vector3(sx * 0.95, 0.65, 0)), Vector3(0.1, 1.3, 0.55), wood.darkened(0.15), 0.02)
	for y in [0.12, 0.68]:
		k.add_box(MeshKit.xf_at(Vector3(0, y, 0)), Vector3(1.95, 0.06, 0.55), wood, 0.02)
		for i in 3:
			k.add_torus(MeshKit.xf_at(Vector3(-0.6 + i * 0.6, y + 0.06, 0.02)), 0.17, 0.05, Color(0.86, 0.72, 0.42), 12, 5)
	k.add_box(MeshKit.xf_at(Vector3(0, 1.32, -0.04)), Vector3(2.1, 0.08, 0.62), wood.darkened(0.25), 0.03)
	k.add_box(MeshKit.xf_at(Vector3(0, 0.65, -0.25)), Vector3(1.9, 1.25, 0.03), wood.lightened(0.12), 0.0)
	BuildUtil.mesh_node(root, k, Materials.world(), "ShelfMesh")
	var body := BuildUtil.static_body(root, "ShelfBody")
	BuildUtil.box_collider(body, MeshKit.xf_at(Vector3(0, 0.65, 0)), Vector3(2.0, 1.3, 0.55))
	_shelf_eggs = Node3D.new()
	root.add_child(_shelf_eggs)
	_label(root, "Egg shelf", Vector3(0, 1.6, 0.1))
	Interactable.attach(root, Vector3(0, 0.5, 0.6), 1.5, _shelf_action, _shelf_use, 1.9)


func _shelf_action(_p: Node) -> String:
	var n := expo.collection.eggs.size()
	if n == 0:
		return "(The egg shelf is empty. Special eggs come from expeditions.)"
	return "Look at the resting eggs (%d)" % n


func _shelf_use(p: Node) -> void:
	shelf_requested.emit(p)


func _refresh_shelf() -> void:
	for c in _shelf_eggs.get_children():
		c.queue_free()
	var eggs := expo.collection.eggs
	for i in mini(eggs.size(), 6):
		var rec: Dictionary = eggs[i]
		var y := 0.12 if i < 3 else 0.68
		var k := MeshKit.new()
		var glow := SpecialEggs.glow_of(rec)
		var base := Color.from_hsv(fposmod(0.08 + float(rec.get("hue", 0.0)), 1.0), 0.25, 0.97)
		var info := SpecialEggs.info(str(rec.get("egg", "")))
		if info.has("base"):
			base = info["base"]
		var prof := []
		for pt: Vector2 in Egg.profile(10):
			prof.append(pt * 0.36)
		k.add_lathe(MeshKit.xf_at(Vector3(-0.6 + (i % 3) * 0.6, y + 0.27, 0.02)), prof, 16, base)
		var mi := BuildUtil.mesh_node(_shelf_eggs, k, Materials.world_glossy(), "Egg%d" % i)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if glow.a > 0.0:
			var g := MeshKit.new()
			var gc := glow
			gc.a = 0.7
			for b in 5:
				var a := TAU * b / 5.0 + i
				g.add_blob(MeshKit.xf_at(Vector3(-0.6 + (i % 3) * 0.6 + cos(a) * 0.1, y + 0.2 + (b % 2) * 0.12, 0.02 + sin(a) * 0.1)), Vector3.ONE * 0.025, gc, 0, 0.0)
			BuildUtil.mesh_node(_shelf_eggs, g, Materials.emissive(), "Glow%d" % i, false)


# --- egg shelf actions (host) ---------------------------------------------------------------------
## Why an egg can't be chosen right now ("" = it can).
func choose_block_reason() -> String:
	match life.phase:
		"empty", "egg":
			if life.phase == "egg" and life.egg and is_instance_valid(life.egg) and life.egg.recovery.is_busy():
				return "Wait until the current egg is safely back."
			return ""
		"creature":
			return "The nest is busy raising a creature. Eggs rest here until it's time to say goodbye."
	return "Not right now."


func choose_egg(index: int, by: Node) -> void:
	if Net.is_client():
		NetSync.request("choose_egg", [index])
		return
	var eggs := expo.collection.eggs
	if index < 0 or index >= eggs.size() or choose_block_reason() != "" or Expedition.away:
		return
	var rec: Dictionary = eggs[index]
	eggs.remove_at(index)
	var shelved := ""
	if life.phase == "egg" and life.egg and is_instance_valid(life.egg):
		var cur := life.shelve_egg()
		eggs.append(cur)
		shelved = " The %s takes its place on the shelf, dozing until you need it." % SpecialEggs.record_label(cur).to_lower()
	life.start_from_record(rec, SHELF + Vector3(0.6, 0, 1.5))
	(by as Player).play_action("work", 0.8)
	expo._tell_all("The %s wakes up! %s%s" % [SpecialEggs.record_label(rec).to_lower(), SpecialEggs.care_hint(rec), shelved], 7.0)
	expo._changed()


# --- curiosity cabinet ------------------------------------------------------------------------
func _build_cabinet() -> void:
	var root := Node3D.new()
	root.name = "CuriosityCabinet"
	root.position = _ground(CABINET)
	root.rotation.y = 0.35
	add_child(root)
	var k := MeshKit.new()
	var wood := Color(0.48, 0.34, 0.42)
	k.add_box(MeshKit.xf_at(Vector3(0, 0.9, -0.05)), Vector3(1.5, 1.8, 0.5), wood, 0.03)
	k.add_box(MeshKit.xf_at(Vector3(0, 0.9, 0.17)), Vector3(1.36, 1.66, 0.06), Color(0.95, 0.9, 0.82), 0.0)
	for y in [0.45, 0.95, 1.45]:
		k.add_box(MeshKit.xf_at(Vector3(0, y, 0.25)), Vector3(1.36, 0.05, 0.22), wood.lightened(0.15), 0.01)
	k.add_lathe(MeshKit.xf_at(Vector3(0, 1.8, -0.05)), [Vector2(0.8, 0.0), Vector2(0.75, 0.08), Vector2(0.0, 0.3)], 4, wood.darkened(0.2), Callable(), true, false)
	BuildUtil.mesh_node(root, k, Materials.world(), "CabinetMesh")
	var body := BuildUtil.static_body(root, "CabinetBody")
	BuildUtil.box_collider(body, MeshKit.xf_at(Vector3(0, 0.9, 0)), Vector3(1.5, 1.8, 0.6))
	_cabinet_items = Node3D.new()
	root.add_child(_cabinet_items)
	_label(root, "Curiosities", Vector3(0, 2.35, 0.1))
	Interactable.attach(root, Vector3(0, 0.5, 0.8), 1.5, _cabinet_action, _cabinet_use, 2.2)


func fittable() -> String:
	var c := expo.collection
	for id: String in IMPROVEMENTS:
		if id in c.improvements:
			continue
		var needs: Dictionary = IMPROVEMENTS[id]["needs"]
		var ok := true
		for item: String in needs:
			if int(c.items.get(item, 0)) < int(needs[item]):
				ok = false
		if ok:
			return id
	return ""


func _first_of_kind(kind: String) -> String:
	var ids := expo.collection.items.keys()
	ids.sort()
	for id: String in ids:
		if Loot.kind_of(id) == kind and int(expo.collection.items[id]) > 0:
			return id
	return ""


func _creature_near(p: Node) -> Creature:
	var c := life.creature
	if c and is_instance_valid(c) and not c.scripted and (p as Node3D).global_position.distance_to(c.global_position) < 6.0 + c.radius():
		return c
	return null


func _cabinet_action(p: Node) -> String:
	var fit := fittable()
	if fit != "":
		return "Fit the %s (%s)" % [IMPROVEMENTS[fit]["name"].to_lower(), IMPROVEMENTS[fit]["effect"].to_lower().trim_suffix(".")]
	var c := _creature_near(p)
	if c and _toy_cool <= 0.0:
		var toy := _first_of_kind("toy")
		if toy != "":
			return "Play with %s using the %s" % [c.creature_name, Loot.item_name(toy).to_lower()]
		var treat := _first_of_kind("ingredient")
		if treat != "":
			return "Share some %s with %s" % [Loot.item_name(treat).to_lower(), c.creature_name]
	var n := 0
	for id: String in expo.collection.items:
		n += int(expo.collection.items[id])
	if n == 0:
		return "(The cabinet waits for treasures from expeditions)"
	return "Admire your curiosities (%d)" % n


func _cabinet_use(p: Node) -> void:
	var c := expo.collection
	var fit := fittable()
	if fit != "":
		var needs: Dictionary = IMPROVEMENTS[fit]["needs"]
		for item: String in needs:
			c.items[item] = int(c.items[item]) - int(needs[item])
			if int(c.items[item]) <= 0:
				c.items.erase(item)
		c.improvements.append(fit)
		c.note("improve", "Fitted the %s." % IMPROVEMENTS[fit]["name"].to_lower())
		(p as Player).play_action("work", 1.0)
		(p as Player).play_sound("purchase", -4.0)
		expo.main.notify("Fitted the %s! %s" % [IMPROVEMENTS[fit]["name"].to_lower(), IMPROVEMENTS[fit]["effect"]], 5.0)
		expo._changed()
		return
	var cr := _creature_near(p)
	if cr and _toy_cool <= 0.0:
		var toy := _first_of_kind("toy")
		var treat := _first_of_kind("ingredient")
		if toy != "":
			_toy_cool = 20.0
			cr.needs.cheer(0.3)
			cr.needs.add("trust", 0.03)
			cr.show_emote("happy", 2.5)
			cr.voice("playful")
			(p as Player).play_action("wave", 0.8)
			expo.main.notify("%s goes wild for the %s!" % [cr.creature_name, Loot.item_name(toy).to_lower()], 3.0)
			return
		if treat != "":
			_toy_cool = 12.0
			c.items[treat] = int(c.items[treat]) - 1
			if int(c.items[treat]) <= 0:
				c.items.erase(treat)
			var mul := 2.0 if "kettle_hearth" in c.improvements else 1.0
			cr.needs.add("hunger", 0.12 * mul)
			cr.needs.cheer(0.15 * mul)
			cr.show_emote("food", 2.5)
			cr.voice("happy")
			expo.main.notify("%s savours the %s." % [cr.creature_name, Loot.item_name(treat).to_lower()], 3.0)
			expo._changed()
			return
	var kinds := {}
	for id: String in c.items:
		var k := Loot.kind_of(id)
		kinds[k] = int(kinds.get(k, 0)) + int(c.items[id])
	var bits := []
	for k: String in Loot.KINDS:
		if kinds.has(k):
			bits.append("%d %s" % [kinds[k], str(Loot.KIND_LABELS.get(k, k)).to_lower()])
	expo.main.notify("Your curiosities: %s. (B lists them all.)" % ", ".join(bits), 4.0)


func _process(delta: float) -> void:
	_toy_cool = maxf(0.0, _toy_cool - delta)


func _refresh_cabinet() -> void:
	for ch in _cabinet_items.get_children():
		ch.queue_free()
	var k := MeshKit.new()
	var kg := MeshKit.new()
	var shown := 0
	var ids := expo.collection.items.keys()
	ids.sort()
	for id: String in ids:
		if shown >= 15 or Loot.kind_of(id) in ["seed", "ingredient", "decor"]:
			continue
		var shelf := int(shown / 5.0)
		var x := -0.52 + (shown % 5) * 0.26
		var y := 0.47 + shelf * 0.5
		var p := Vector3(x, y, 0.27)
		var col: Color = Loot.info(id).get("color", Color(0.8, 0.7, 0.5))
		match Loot.kind_of(id):
			"mineral":
				var gc := col
				gc.a = 0.5
				kg.add_lathe(MeshKit.xf_at(p), [Vector2(0.05, 0), Vector2(0.05, 0.1), Vector2(0, 0.16)], 6, gc, Callable(), true, false)
			"toy":
				k.add_blob(MeshKit.xf_at(p + Vector3(0, 0.07, 0)), Vector3.ONE * 0.07, col, 1, 0.05)
			"tool":
				k.add_stick(p, p + Vector3(0.04, 0.2, 0), 0.015, 0.012, col, 4)
				k.add_box(MeshKit.xf_at(p + Vector3(0.0, 0.03, 0)), Vector3(0.08, 0.06, 0.04), col.darkened(0.2), 0.01)
			"artefact":
				k.add_lathe(MeshKit.xf_at(p), [Vector2(0.06, 0), Vector2(0.04, 0.08), Vector2(0.06, 0.16), Vector2(0.0, 0.17)], 8, col, Callable(), true, false)
			_:
				k.add_box(MeshKit.xf_at(p + Vector3(0, 0.05, 0), 0.4), Vector3(0.12, 0.1, 0.08), col, 0.02)
		shown += 1
	if not k.is_empty():
		BuildUtil.mesh_node(_cabinet_items, k, Materials.world_glossy(), "Items")
	if not kg.is_empty():
		BuildUtil.mesh_node(_cabinet_items, kg, Materials.emissive(), "Gems", false)


# --- decor -----------------------------------------------------------------------------------------
func _refresh_decor() -> void:
	for ch in _decor.get_children():
		ch.queue_free()
	var placed := 0
	var ids := expo.collection.items.keys()
	ids.sort()
	var k := MeshKit.new()
	var kg := MeshKit.new()
	for id: String in ids:
		if Loot.kind_of(id) != "decor":
			continue
		for _n in mini(int(expo.collection.items[id]), 2):
			if placed >= DECOR_SPOTS.size():
				break
			var p := _ground(DECOR_SPOTS[placed])
			_decor_piece(k, kg, id, p, placed)
			placed += 1
	if not k.is_empty():
		BuildUtil.mesh_node(_decor, k, Materials.world(), "DecorMesh")
	if not kg.is_empty():
		BuildUtil.mesh_node(_decor, kg, Materials.emissive(), "DecorGlow", false)


func _decor_piece(k: MeshKit, kg: MeshKit, id: String, p: Vector3, i: int) -> void:
	var col: Color = Loot.info(id).get("color", Color(0.8, 0.7, 0.5))
	match id:
		"fairy_lantern", "mushroom_lamp":
			k.add_cylinder(MeshKit.xf_at(p), 0.04, 0.035, 0.9, 6, BuildUtil.WOOD_DARK)
			var g := col
			g.a = 0.85
			if id == "mushroom_lamp":
				kg.add_lathe(MeshKit.xf_at(p + Vector3(0, 0.9, 0)), [Vector2(0.22, 0), Vector2(0.2, 0.08), Vector2(0.0, 0.18)], 12, g, Callable(), true, false)
			else:
				kg.add_blob(MeshKit.xf_at(p + Vector3(0, 0.98, 0)), Vector3(0.1, 0.13, 0.1), g, 1, 0.0)
				k.add_lathe(MeshKit.xf_at(p + Vector3(0, 1.1, 0)), [Vector2(0.12, 0), Vector2(0.0, 0.08)], 6, BuildUtil.WOOD_DARK, Callable(), true, false)
		"mossy_gnome":
			k.add_lathe(MeshKit.xf_at(p), [Vector2(0.14, 0), Vector2(0.13, 0.2), Vector2(0.09, 0.28)], 10, Color(0.36, 0.5, 0.7), Callable(), true, false)
			k.add_blob(MeshKit.xf_at(p + Vector3(0, 0.34, 0)), Vector3(0.09, 0.08, 0.09), Color(0.98, 0.82, 0.7), 1, 0.02)
			k.add_blob(MeshKit.xf_at(p + Vector3(0, 0.26, 0.07)), Vector3(0.08, 0.08, 0.05), Color(0.95, 0.95, 0.95), 1, 0.1)
			k.add_lathe(MeshKit.xf_at(p + Vector3(0, 0.38, 0)), [Vector2(0.1, 0), Vector2(0.0, 0.26)], 10, Color(0.85, 0.25, 0.22), Callable(), true, false)
			k.add_blob(MeshKit.xf_at(p + Vector3(0, 0.05, 0)), Vector3(0.18, 0.05, 0.18), Color(0.42, 0.58, 0.3), 1, 0.3)
		"crystal_windchime":
			k.add_stick(p, p + Vector3(0, 1.3, 0), 0.03, 0.025, BuildUtil.WOOD_DARK, 5)
			k.add_stick(p + Vector3(0, 1.25, 0), p + Vector3(0.35, 1.25, 0), 0.02, 0.02, BuildUtil.WOOD_DARK, 4)
			for c in 4:
				var g := col
				g.a = 0.6
				kg.add_lathe(MeshKit.xf_at(p + Vector3(0.1 + c * 0.07, 0.95 - (c % 2) * 0.06, 0)), [Vector2(0.02, 0), Vector2(0.02, 0.18), Vector2(0, 0.24)], 6, g, Callable(), true, false)
		"bunting":
			k.add_cylinder(MeshKit.xf_at(p + Vector3(-0.8, 0, 0)), 0.04, 0.04, 1.4, 6, BuildUtil.WOOD_DARK)
			k.add_cylinder(MeshKit.xf_at(p + Vector3(0.8, 0, 0)), 0.04, 0.04, 1.4, 6, BuildUtil.WOOD_DARK)
			for f in 7:
				var x := -0.7 + f * 0.233
				var sag := -0.12 * (1.0 - pow((x / 0.8), 2.0))
				var fc: Color = [Color(0.92, 0.4, 0.35), Color(0.98, 0.8, 0.35), Color(0.45, 0.7, 0.85), Color(0.6, 0.8, 0.45)][f % 4]
				k.add_tri(MeshKit.xf_at(p + Vector3(x, 1.32 + sag, 0)), Vector3(-0.08, 0, 0), Vector3(0.08, 0, 0), Vector3(0, -0.18, 0), fc)
				k.add_tri(MeshKit.xf_at(p + Vector3(x, 1.32 + sag, 0)), Vector3(0.08, 0, 0), Vector3(-0.08, 0, 0), Vector3(0, -0.18, 0), fc)
		"wicker_bird":
			k.add_cylinder(MeshKit.xf_at(p), 0.04, 0.04, 0.8, 6, BuildUtil.WOOD_DARK)
			k.add_blob(MeshKit.xf_at(p + Vector3(0, 0.9, 0), i), Vector3(0.12, 0.1, 0.18), col, 1, 0.15)
			k.add_blob(MeshKit.xf_at(p + Vector3(0, 0.98, 0.14), i), Vector3(0.07, 0.07, 0.07), col.lightened(0.1), 1, 0.1)
		_:
			k.add_blob(MeshKit.xf_at(p + Vector3(0, 0.15, 0)), Vector3(0.15, 0.15, 0.15), col, 1, 0.1)


func refresh() -> void:
	var c := expo.collection
	Collection.fitted = c.improvements.duplicate()
	var key := str(c.eggs.size()) + str(c.items) + str(c.improvements)
	if key == _shown_key:
		return
	_shown_key = key
	_refresh_shelf()
	_refresh_cabinet()
	_refresh_decor()


# --- save ------------------------------------------------------------------------------------
func save_state() -> Dictionary:
	return {"bed": bed.net_state()}


func load_state(d: Dictionary) -> void:
	var b: Dictionary = d.get("bed", {})
	if not b.is_empty():
		bed.net_apply(b)
