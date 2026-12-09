class_name Homestead
extends Node3D
## Owns the Milestone 002 care stations and answers the creature's
## questions about the world ("is there food in the bowl?", "where is a ripe
## carrot?"). All stations act on the gardener passed to them, so any number
## of gardeners can share the homestead.

signal dropping_added(in_potty: bool)
signal remark(text: String)

const L := preload("res://src/world/layout.gd")
const U := preload("res://src/world/build_util.gd")

const NAP_SPOTS := [
	[Vector3(0.6, 0, 1.4), "in the middle of the plaza"],
	[Vector3(8.2, 0, -5.4), "in the warm greenhouse"],
	[Vector3(-2.0, 0, -0.9), "right next to the well"],
	[Vector3(0.2, 0, 10.4), "across the garden path"],
	[Vector3(-8.0, 0, -3.6), "on the cottage doorstep"],
	[Vector3(4.2, 0, -2.5), "on the greenhouse path"],
	[Vector3(-4.6, 0, 4.4), "in front of the garden gate"],
]

var players: Array = []
var plots: Array[GardenPlot] = []
var bowl: FeedBowl
var trough: WaterTrough
var kitchen: Kitchen
var knockables: Array[Knockable] = []
var bell: Node3D
var bedding_dirt := 0.0
var compost := 0
var resolver: AssetResolver
var _dirt_mesh: MeshInstance3D
var _dirt_shown := -1
var _items_root: Node3D


func build(res: AssetResolver, diorama: Diorama) -> void:
	name = "Homestead"
	resolver = res
	_items_root = Node3D.new()
	_items_root.name = "Items"
	add_child(_items_root)
	# garden plots
	for b in Garden.BEDS:
		var plot := GardenPlot.new()
		plot.name = "Plot_" + str(b[1])
		var c: Vector3 = b[0]
		plot.position = Vector3(c.x, L.height_at(c.x, c.z), c.z)
		add_child(plot)
		plot.setup(b[1], Garden.bed_size(c))
		plots.append(plot)
	reset_garden()
	# feeding bowl and water trough by the nest
	bowl = FeedBowl.new()
	bowl.name = "FeedBowl"
	bowl.position = _ground(L.BOWL)
	add_child(bowl)
	bowl.build(res)
	trough = WaterTrough.new()
	trough.name = "WaterTrough"
	trough.position = _ground(L.TROUGH)
	trough.rotation.y = 0.35
	add_child(trough)
	trough.build()
	kitchen = Kitchen.new()
	kitchen.name = "Kitchen"
	kitchen.position = _ground(L.KITCHEN)
	kitchen.rotation.y = PI * 0.5
	add_child(kitchen)
	kitchen.build(res)
	_build_well(diorama.well)
	_build_tool_rack()
	_build_straw_and_bedding()
	_build_potty()
	_build_bell()
	for kd in L.KNOCKABLES:
		var kn := Knockable.new()
		var p: Vector3 = kd[1]
		kn.build(kd[0], _ground(p) + Vector3(0, 0.02, 0), res)
		add_child(kn)
		knockables.append(kn)
	# stable network ids for the shared stations
	NetSync.reg(self, "home")
	for i in plots.size():
		NetSync.reg(plots[i], "plot%d" % i)
	NetSync.reg(bowl, "bowl")
	NetSync.reg(trough, "trough")
	NetSync.reg(kitchen, "kitchen")
	for i in knockables.size():
		NetSync.reg(knockables[i], "k%d" % i, true)
	spawn_tools()


## Puts the bucket, brush, scoop and ball back in their homes.
func spawn_tools() -> void:
	if Net.is_client():
		return
	for ch in _items_root.get_children():
		ch.queue_free()
	Pickup.spawn(_items_root, {"kind": "bucket", "water": 0, "home": L.BUCKET_HOME}, _ground(L.BUCKET_HOME) + Vector3(0, 0.25, 0), resolver)
	Pickup.spawn(_items_root, {"kind": "brush", "home": L.TOOL_RACK + Vector3(-0.35, 0, 0.35)}, _ground(L.TOOL_RACK) + Vector3(-0.35, 0.25, 0.35), resolver)
	Pickup.spawn(_items_root, {"kind": "scoop", "full": false, "home": L.TOOL_RACK + Vector3(0.35, 0, 0.35)}, _ground(L.TOOL_RACK) + Vector3(0.35, 0.25, 0.35), resolver)
	Pickup.spawn(_items_root, {"kind": "ball", "home": L.BALL_HOME}, _ground(L.BALL_HOME) + Vector3(0, 0.3, 0), resolver)


func items_root() -> Node3D:
	return _items_root


func reset_garden() -> void:
	var starts := {"carrot": [GardenPlot.Stage.RIPE, 1.0], "cabbage": [GardenPlot.Stage.GROWING, 0.55], "lettuce": [GardenPlot.Stage.RIPE, 1.0]}
	for plot in plots:
		var s: Array = starts.get(plot.kind, [GardenPlot.Stage.EMPTY, 0.0])
		plot.set_state(s[0], s[1], 0.6, Balance.PLOT_YIELD)


func reset_for_new_egg() -> void:
	bedding_dirt = 0.0
	_update_dirt()
	bowl.set_food({})
	trough.fill(1.0)
	for d in get_tree().get_nodes_in_group("droppings"):
		d.queue_free()
	for k in knockables:
		k.reset()


func _process(_delta: float) -> void:
	_update_dirt()


func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, L.height_at(p.x, p.z), p.z)


# --- creature-facing API ------------------------------------------------------
func bed_point() -> Vector3:
	return L.NEST


func bedding_clean() -> float:
	return 1.0 - bedding_dirt


func soil_bedding(amount: float) -> void:
	bedding_dirt = clampf(bedding_dirt + amount, 0.0, 1.0)


func potty_point(rng: RandomNumberGenerator) -> Vector3:
	var a := rng.randf() * TAU
	return L.POTTY + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.5)


func ripe_plot(from: Vector3) -> GardenPlot:
	var best: GardenPlot = null
	var bd := INF
	for p in plots:
		if p.ripe_count() > 0:
			var d := p.global_position.distance_to(from)
			if d < bd:
				bd = d
				best = p
	return best


func random_knockable(from: Vector3, r: float) -> Knockable:
	var c: Array[Knockable] = []
	for k in knockables:
		if k.is_upright() and k.global_position.distance_to(from) < r:
			c.append(k)
	return c.pick_random() if not c.is_empty() else null


func free_ball() -> Node3D:
	for b in get_tree().get_nodes_in_group("balls"):
		if b.is_inside_tree():
			return b
	return null


func odd_nap_spot(rng: RandomNumberGenerator) -> Vector3:
	var s: Array = NAP_SPOTS[rng.randi() % NAP_SPOTS.size()]
	return s[0]


func describe_spot(p: Vector3) -> String:
	var best := "right where it stood"
	var bd := 3.5
	for s in NAP_SPOTS:
		var d := Vector2(p.x - s[0].x, p.z - s[0].z).length()
		if d < bd:
			bd = d
			best = s[1]
	if Vector2(p.x - L.NEST.x, p.z - L.NEST.z).length() < 2.5:
		best = "by the nest"
	elif L.GARDEN_RECT.grow(0.5).has_point(Vector2(p.x, p.z)):
		best = "in the vegetable garden"
	return best


func add_dropping(p: Vector3, growth: float, in_potty: bool) -> void:
	var d := Dropping.new()
	d.position = _ground(p)
	d.rotation.y = randf() * TAU
	add_child(d)
	d.build(0.6 + growth * 2.4, in_potty)
	NetSync.spawned(d, "dropping", {"size": d.size, "potty": in_potty, "pos": d.position, "rot": d.rotation.y})
	if resolver:
		var a := AudioStreamPlayer3D.new()
		a.stream = resolver.get_audio("drop")
		a.pitch_scale = 0.6
		a.volume_db = -8.0
		d.add_child(a)
		a.play()
	dropping_added.emit(in_potty)


func droppings_near(p: Vector3, r: float) -> int:
	var n := 0
	for d in get_tree().get_nodes_in_group("droppings"):
		if not d.in_potty and d.global_position.distance_to(p) < r:
			n += 1
	return n


func mess_count() -> int:
	var n := 0
	for d in get_tree().get_nodes_in_group("droppings"):
		if not d.in_potty:
			n += 1
	return n


# --- builders ---------------------------------------------------------------
func _build_well(well: Node3D) -> void:
	var it := Interactable.attach(self, _ground(L.WELL) + Vector3(0.0, 0.0, 0.0), 2.1, func(player: Node) -> String:
		var held: Dictionary = player.held
		if held.get("kind", "") == "bucket" and int(held.get("water", 0)) < Balance.BUCKET_USES:
			return "Draw water from the well"
		if held.is_empty():
			return "(fetch the bucket beside the well)"
		return "", func(player: Node) -> void:
		var held: Dictionary = player.held
		if held.get("kind", "") != "bucket":
			return
		var nh := held.duplicate()
		nh["water"] = Balance.BUCKET_USES
		player.play_action("work", 1.4)
		player.play_sound("well_crank")
		if well and well.has_meta("swing"):
			var sw: Node3D = well.get_meta("swing")
			var tw := create_tween()
			tw.tween_property(sw, "rotation:x", sw.rotation.x + TAU, 1.3)
		get_tree().create_timer(1.3).timeout.connect(func() -> void:
			if player.held.get("kind", "") == "bucket":
				player.set_held(nh)
				player.play_sound("water_pour", -6.0, 1.3)), 1.6)
	it.name = "WellInteract"


func _build_tool_rack() -> void:
	var k := MeshKit.new()
	var p := _ground(L.TOOL_RACK)
	for sx in [-0.7, 0.7]:
		k.add_box(MeshKit.xf_at(p + Vector3(sx, 0.55, 0)), Vector3(0.09, 1.1, 0.09), U.WOOD, 0.02)
	k.add_box(MeshKit.xf_at(p + Vector3(0, 1.05, 0)), Vector3(1.6, 0.1, 0.1), U.WOOD_DARK, 0.02)
	k.add_box(MeshKit.xf_at(p + Vector3(0, 1.25, 0.02)), Vector3(1.0, 0.24, 0.04), U.WOOD_LIGHT, 0.02)
	k.add_box(MeshKit.xf_at(p + Vector3(0, 0.12, 0.35)), Vector3(1.5, 0.12, 0.5), U.WOOD_LIGHT, 0.02)
	for i in 3:
		k.add_stick(p + Vector3(-0.4 + i * 0.4, 0.98, 0.04), p + Vector3(-0.4 + i * 0.4, 0.95, 0.16), 0.015, 0.012, U.IRON, 4)
	Props.rake(k, p + Vector3(-0.5, 0, -0.1), 0.0)
	U.mesh_node(self, k, Materials.world(), "ToolRack")
	var body := U.static_body(self, "ToolRackBody")
	U.box_collider(body, MeshKit.xf_at(p + Vector3(0, 0.6, 0)), Vector3(1.6, 1.2, 0.15))
	var sign := Label3D.new()
	sign.text = "TOOLS"
	sign.font_size = 36
	sign.modulate = Color(0.35, 0.22, 0.15)
	sign.outline_size = 0
	sign.pixel_size = 0.005
	sign.position = p + Vector3(0, 1.25, 0.05)
	add_child(sign)


func _build_straw_and_bedding() -> void:
	var k := MeshKit.new()
	var p := _ground(L.STRAW_STACK)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	k.add_box(MeshKit.xf_at(p + Vector3(0, 0.25, 0), 0.4), Vector3(0.9, 0.5, 0.55), U.STRAW, 0.1)
	k.add_box(MeshKit.xf_at(p + Vector3(0.1, 0.7, 0), 0.2), Vector3(0.85, 0.42, 0.5), U.STRAW.lightened(0.05), 0.1)
	for i in 14:
		var b := p + Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(0.1, 0.9), rng.randf_range(-0.3, 0.3))
		k.add_stick(b, b + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0, 0.2), rng.randf_range(-0.3, 0.3)), 0.01, 0.006, Color(0.95, 0.82, 0.5), 3)
	U.mesh_node(self, k, Materials.world(), "StrawStack")
	var body := U.static_body(self, "StrawBody")
	U.box_collider(body, MeshKit.xf_at(p + Vector3(0, 0.45, 0), 0.3), Vector3(0.9, 0.9, 0.6))
	Interactable.attach(self, p, 1.5, func(player: Node) -> String:
		return "Take an armful of straw" if player.held.is_empty() else "", func(player: Node) -> void:
		if player.take({"kind": "straw", "home": L.STRAW_STACK}):
			player.play_sound("nest_rustle", -2.0), 1.4)
	# bedding: dirt patches on the quilt appear as it gets soiled
	_dirt_mesh = MeshInstance3D.new()
	_dirt_mesh.name = "BeddingDirt"
	add_child(_dirt_mesh)
	Interactable.attach(self, _ground(L.NEST), L.NEST_RADIUS + 0.9, func(player: Node) -> String:
		if player.held.get("kind", "") == "straw":
			return "Refresh the bedding" if bedding_dirt > 0.05 else "(the bedding is still fresh)"
		return "", func(player: Node) -> void:
		if player.held.get("kind", "") == "straw" and bedding_dirt > 0.05:
			player.clear_held()
			player.play_action("work", 1.4)
			player.play_sound("nest_rustle")
			bedding_dirt = 0.0
			remark.emit("Fresh, sweet-smelling straw in the nest."), 0.9)


func _update_dirt() -> void:
	var n := int(bedding_dirt * 8.0)
	if n == _dirt_shown:
		return
	_dirt_shown = n
	if n == 0:
		_dirt_mesh.mesh = null
		return
	var k := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in n:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.2, L.NEST_RADIUS - 0.3)
		var p := L.NEST + Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = L.height_at(p.x, p.z) + 0.1
		k.add_blob(MeshKit.xf_at(p, rng.randf() * TAU), Vector3(rng.randf_range(0.15, 0.3), 0.025, rng.randf_range(0.12, 0.22)), Color(0.5, 0.4, 0.26), 1, 0.3, i)
	_dirt_mesh.mesh = k.commit(Materials.world())


func _build_potty() -> void:
	var k := MeshKit.new()
	var p := _ground(L.POTTY)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	k.add_cylinder(MeshKit.xf_at(p + Vector3(0, -0.02, 0)), 1.0, 0.95, 0.05, 20, Color(0.86, 0.76, 0.56))
	for i in 16:
		var a := TAU * i / 16.0
		k.add_blob(MeshKit.xf_at(p + Vector3(cos(a) * 1.02, 0.03, sin(a) * 1.02), -a), Vector3(0.12, 0.07, 0.1), U.vary(U.STONE, rng, 0.08), 1, 0.25, i)
	# little sign with a flower
	var sp := p + Vector3(0.75, 0, -0.75)
	k.add_box(MeshKit.xf_at(sp + Vector3(0, 0.4, 0)), Vector3(0.05, 0.8, 0.05), U.WOOD, 0.01)
	k.add_box(MeshKit.xf_at(sp + Vector3(0, 0.75, 0), 0.6), Vector3(0.36, 0.22, 0.03), U.WOOD_LIGHT, 0.02)
	U.mesh_node(self, k, Materials.world(), "PottyPatch")
	var sign := Label3D.new()
	sign.text = "POTTY"
	sign.font_size = 30
	sign.modulate = Color(0.4, 0.25, 0.15)
	sign.pixel_size = 0.004
	sign.position = sp + Vector3(0, 0.75, 0)
	sign.rotation.y = 0.6
	sign.translate_object_local(Vector3(0, 0, 0.02))
	add_child(sign)
	# compost bin
	var ck := MeshKit.new()
	var cp := _ground(L.COMPOST)
	for side in 4:
		var a := side * PI * 0.5
		var dir := Vector3(cos(a), 0, sin(a))
		for s in 4:
			ck.add_box(MeshKit.xf_at(cp + dir * 0.42 + Vector3(0, 0.1 + s * 0.16, 0), -a + PI * 0.5), Vector3(0.9, 0.11, 0.05), U.WOOD.darkened(0.05 * (s % 2)), 0.01)
	ck.add_blob(MeshKit.xf_at(cp + Vector3(0, 0.45, 0)), Vector3(0.38, 0.18, 0.38), Color(0.32, 0.24, 0.16), 1, 0.3, 3)
	U.mesh_node(self, ck, Materials.world(), "Compost")
	var body := U.static_body(self, "CompostBody")
	U.box_collider(body, MeshKit.xf_at(cp + Vector3(0, 0.35, 0)), Vector3(0.95, 0.7, 0.95))
	Interactable.attach(self, cp, 1.5, func(player: Node) -> String:
		if player.held.get("kind", "") == "scoop" and player.held.get("full", false):
			return "Empty the scoop onto the compost"
		return "", func(player: Node) -> void:
		var nh: Dictionary = player.held.duplicate()
		nh["full"] = false
		player.set_held(nh)
		player.play_action("work", 0.8)
		player.play_sound("scoop")
		compost += 1, 1.0)


func _build_bell() -> void:
	bell = Node3D.new()
	bell.name = "FarewellBell"
	var arch_y := L.height_at(0, L.BELL.z) + 2.05
	bell.position = Vector3(0.75, arch_y - 0.08, L.BELL.z)
	add_child(bell)
	var k := MeshKit.new()
	k.add_stick(Vector3.ZERO, Vector3(0, -0.25, 0), 0.01, 0.01, Color(0.8, 0.7, 0.5), 3)
	k.add_lathe(MeshKit.xf_at(Vector3(0, -0.52, 0)), [Vector2(0.17, 0.0), Vector2(0.15, 0.04), Vector2(0.11, 0.16), Vector2(0.09, 0.26), Vector2(0.0, 0.28)], 16, Color(0.95, 0.74, 0.3), Callable(), false, false)
	k.add_blob(MeshKit.xf_at(Vector3(0, -0.54, 0)), Vector3(0.04, 0.04, 0.04), Color(0.7, 0.55, 0.25), 0, 0.0)
	var mi := U.mesh_node(bell, k, Materials.world_glossy(), "Bell")
	mi.name = "BellMesh"


# --- network mirror -------------------------------------------------------------
func net_state() -> Dictionary:
	return {"bd": Net.q(bedding_dirt, 0.05), "cp": compost}


func net_apply(d: Dictionary) -> void:
	bedding_dirt = float(d.get("bd", bedding_dirt))
	compost = int(d.get("cp", compost))
