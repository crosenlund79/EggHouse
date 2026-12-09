class_name Homestead
extends Node3D
## Owns the Milestone 002 care stations and answers the creature's
## questions about the world ("is there food in the bowl?", "where is a ripe
## carrot?"). All stations act on the gardener passed to them, so any number
## of gardeners can share the homestead.

signal dropping_added(in_potty: bool)
signal remark(text: String)
signal board_requested(by: Node)
signal scrapbook_requested(by: Node)

const TOOL_KINDS := ["bucket", "brush", "scoop", "ball"]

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
var cart: EggCart
var pantry: Pantry
var props: UpgradeProps
## Tools lost over the edge: [{"item": {}, "left": seconds}]
var lost_tools: Array = []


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
	# M003: egg cart, pantry, upgrade props, notice board, scrapbook, tinker
	cart = EggCart.new()
	cart.position = _ground(L.EGG_CART)
	cart.rotation.y = L.EGG_CART_YAW
	add_child(cart)
	cart.build(res)
	pantry = Pantry.new()
	pantry.position = _ground(L.PANTRY)
	pantry.rotation.y = PI * 0.5
	add_child(pantry)
	pantry.build(res)
	props = UpgradeProps.new()
	add_child(props)
	props.build(diorama.fader)
	_build_board()
	_build_scrapbook()
	_build_tinker()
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
	NetSync.reg(cart, "cart")
	NetSync.reg(pantry, "pantry")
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


func _process(delta: float) -> void:
	_update_dirt()
	if Net.simulates() and not lost_tools.is_empty():
		var sim := Balance.scaled(delta)
		for lt: Dictionary in lost_tools.duplicate():
			lt["left"] = float(lt["left"]) - sim
			if float(lt["left"]) <= 0.0:
				lost_tools.erase(lt)
				_return_tool(lt["item"])
				remark.emit("The %s turned up again by its spot. Tools have a way of coming home." % Items.label(lt["item"]))


func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, L.height_at(p.x, p.z), p.z)


# --- creature-facing API ------------------------------------------------------
func bed_point() -> Vector3:
	return L.NEST


func bedding_clean() -> float:
	return 1.0 - bedding_dirt


func bucket_uses() -> int:
	return Balance.BUCKET_USES + 2 * Economy.lvl("watering")


func soil_bedding(amount: float) -> void:
	amount *= [1.0, 0.65, 0.35][clampi(Economy.lvl("bedding"), 0, 2)]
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


## Loose items for helping or pilfering. kinds: item kinds ("food" = any
## food). away_from_home: only items lying away from their spot.
func loose_item(from: Vector3, r: float, kinds: Array, away_from_home: bool) -> Pickup:
	var best: Pickup = null
	var bd := r
	for ch in _items_root.get_children():
		var pk := ch as Pickup
		if pk == null or pk.is_queued_for_deletion() or not pk.is_inside_tree():
			continue
		var k: String = pk.item.get("kind", "")
		if not (k in kinds or ("food" in kinds and Items.is_food(pk.item))):
			continue
		var at_home := pk.global_position.distance_to(pk.home) < 2.0
		if away_from_home == at_home:
			continue
		var d := pk.global_position.distance_to(from)
		if d < bd:
			bd = d
			best = pk
	return best


## Puts a carried item back down (tools on their spot, food in the bowl or
## the pantry); returns a short phrase for the remark.
func deliver(item: Dictionary, at: Vector3) -> String:
	if Items.is_food(item):
		if not bowl.has_food():
			bowl.set_food(item)
			return "into the bowl"
		if pantry and pantry.store(item):
			return "into the pantry"
		Pickup.spawn(_items_root, item, at + Vector3(0, 0.4, 0), resolver)
		return "at your feet"
	var hp: Vector3 = item.get("home", L.TOOL_RACK)
	Pickup.spawn(_items_root, item, _ground(hp) + Vector3(0, 0.25, 0), resolver)
	return "back to its spot"


func growing_plot(from: Vector3) -> GardenPlot:
	var best: GardenPlot = null
	var bd := 16.0
	for p in plots:
		if p.stage == GardenPlot.Stage.GROWING and p.growth > 0.15:
			var d := p.global_position.distance_to(from)
			if d < bd:
				bd = d
				best = p
	return best


## A spot on the main path where a big creature lying down is in the way.
func path_block_spot(rng: RandomNumberGenerator) -> Vector3:
	var spots := [L.PLAZA + Vector3(0, 0, -1.6), Vector3(-1.2, 0, -2.6), Vector3(4.6, 0, -1.6), Vector3(-2.2, 0, 4.2)]
	return spots[rng.randi() % spots.size()]


## Where a creature that loves warmth or coolness goes to enjoy it.
func comfort_spot(warm: bool) -> Vector3:
	if warm:
		return L.GREENHOUSE + Vector3(0, 0, L.GREENHOUSE_SIZE.y * 0.5 + 1.3)
	return Vector3(L.ICE_POOL_RECT.position.x + L.ICE_POOL_RECT.size.x * 0.5, 0, L.ICE_POOL_RECT.end.y + 1.2)


## Playground toys built so far: [{pos, kind}].
func toys() -> Array:
	var out := []
	for t: Array in UpgradeProps.TOYS:
		if Economy.lvl("playground") >= int(t[0]):
			out.append({"pos": t[1], "kind": t[2]})
	return out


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
		if held.get("kind", "") == "bucket" and int(held.get("water", 0)) < bucket_uses():
			return "Draw water from the well"
		if held.is_empty():
			return "(fetch the bucket beside the well)"
		return "", func(player: Node) -> void:
		var held: Dictionary = player.held
		if held.get("kind", "") != "bucket":
			return
		var nh := held.duplicate()
		nh["water"] = bucket_uses()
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
	return {"bd": Net.q(bedding_dirt, 0.05), "cp": compost, "lt": lost_tools.size()}


func net_apply(d: Dictionary) -> void:
	bedding_dirt = float(d.get("bd", bedding_dirt))
	compost = int(d.get("cp", compost))
	# the guest only needs the count, for the tinker's prompt
	var n := int(d.get("lt", 0))
	lost_tools.resize(n)
	for i in n:
		if not (lost_tools[i] is Dictionary):
			lost_tools[i] = {"item": {}, "left": 0.0}


# --- M003: notice board, scrapbook, lost tools ----------------------------------------
func _build_board() -> void:
	var p := _ground(L.UPGRADE_BOARD)
	var k := MeshKit.new()
	k.jitter = 0.03
	for sx in [-0.55, 0.55]:
		k.add_stick(p + Vector3(sx, 0, 0), p + Vector3(sx, 1.9, 0), 0.06, 0.05, U.WOOD_DARK)
	k.add_box(MeshKit.xf_at(p + Vector3(0, 1.35, 0)), Vector3(1.3, 0.85, 0.08), U.WOOD_LIGHT, 0.03)
	k.add_lathe(Transform3D(Basis(), p + Vector3(0, 1.85, 0)), [Vector2(0.85, 0), Vector2(0.0, 0.32)], 4, Color(0.72, 0.4, 0.3))
	var notes := [Color(0.98, 0.95, 0.85), Color(0.95, 0.85, 0.7), Color(0.85, 0.92, 0.98), Color(0.98, 0.9, 0.9)]
	for i in 4:
		k.add_box(MeshKit.xf_at(p + Vector3(-0.38 + (i % 2) * 0.5 + (i / 2) * 0.12, 1.5 - (i / 2) * 0.33, 0.05), 0.0, Vector3.ONE, Vector3(0, 0, (i - 1.5) * 0.08)), Vector3(0.36, 0.26, 0.01), notes[i], 0.0)
	U.mesh_node(self, k, Materials.world(), "NoticeBoard")
	var lbl := Label3D.new()
	lbl.text = "Upgrades"
	lbl.font_size = 40
	lbl.outline_size = 8
	lbl.modulate = Color(0.42, 0.26, 0.2)
	lbl.outline_modulate = Color(1, 0.96, 0.88)
	lbl.pixel_size = 0.005
	lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	lbl.position = p + Vector3(0, 2.3, 0)
	add_child(lbl)
	Interactable.attach(self, p + Vector3(0, 0.5, 0.5), 1.5, func(_player: Node) -> String:
		return "Look at the upgrade board", func(player: Node) -> void: board_requested.emit(player), 2.4)


func _build_scrapbook() -> void:
	var p := _ground(L.SCRAPBOOK)
	var k := MeshKit.new()
	k.jitter = 0.02
	k.add_stick(p, p + Vector3(0, 0.95, 0), 0.07, 0.05, U.WOOD_DARK)
	k.add_box(MeshKit.xf_at(p + Vector3(0, 1.0, 0), 0.0, Vector3.ONE, Vector3(-0.45, 0, 0)), Vector3(0.6, 0.05, 0.45), U.WOOD, 0.02)
	k.add_box(MeshKit.xf_at(p + Vector3(-0.13, 1.06, 0.0), 0.0, Vector3.ONE, Vector3(-0.45, 0, 0.08)), Vector3(0.25, 0.04, 0.34), Color(0.98, 0.95, 0.87), 0.01)
	k.add_box(MeshKit.xf_at(p + Vector3(0.13, 1.06, 0.0), 0.0, Vector3.ONE, Vector3(-0.45, 0, -0.08)), Vector3(0.25, 0.04, 0.34), Color(0.98, 0.95, 0.87), 0.01)
	k.add_box(MeshKit.xf_at(p + Vector3(0, 1.03, 0.0), 0.0, Vector3.ONE, Vector3(-0.45, 0, 0)), Vector3(0.56, 0.03, 0.38), Color(0.7, 0.35, 0.35), 0.01)
	U.mesh_node(self, k, Materials.world(), "Scrapbook")
	Interactable.attach(self, p + Vector3(0, 0.6, 0.4), 1.4, func(_player: Node) -> String:
		return "Open the scrapbook", func(player: Node) -> void: scrapbook_requested.emit(player), 1.7)


func _build_tinker() -> void:
	Interactable.attach(self, _ground(L.TOOL_RACK) + Vector3(0, 0.4, 0.6), 1.3, _tinker_action, _tinker_use, 1.9)


func tinker_cost() -> int:
	return maxi(1, Balance.TOOL_RECOVERY_COST - 2 * Economy.lvl("tools"))


## Tools that are lost, hidden or carried far away (not in anyone's hands).
func missing_tools() -> int:
	var n := lost_tools.size()
	for pk in _items_root.get_children():
		if pk is Pickup and not pk.is_queued_for_deletion() and pk.item.get("kind", "") in TOOL_KINDS:
			var hv: Vector3 = pk.item.get("home", pk.global_position)
			if pk.global_position.distance_to(hv) > 9.0:
				n += 1
	return n


func _tinker_action(player: Node) -> String:
	if not player.held.is_empty():
		return ""
	var n := missing_tools()
	if n == 0:
		return ""
	var cost := tinker_cost()
	var purse := Economy.instance.acorns if Economy.instance else 0
	if purse < cost:
		return "(the tinker fetches lost tools for %d acorns — or wait, they come back on their own)" % cost
	return "Ask the tinker to fetch %d lost tool%s · %d acorns" % [n, "" if n == 1 else "s", cost]


func _tinker_use(player: Node) -> void:
	if missing_tools() == 0 or Economy.instance == null or not Economy.instance.spend(tinker_cost()):
		return
	player.play_action("wave", 0.6)
	player.play_sound("bell", -10.0, 1.6)
	recover_tools()
	remark.emit("A whistle, a clatter: the tinker brings every lost tool back to the rack.")


## Every lost or far-flung tool back to its spot (the tinker; dev tools).
func recover_tools() -> void:
	for lt: Dictionary in lost_tools:
		_return_tool(lt["item"])
	lost_tools.clear()
	for pk in _items_root.get_children():
		if pk is Pickup and pk.item.get("kind", "") in TOOL_KINDS:
			var hv: Vector3 = pk.item.get("home", pk.global_position)
			if pk.global_position.distance_to(hv) > 9.0:
				pk.queue_free()
				_return_tool(pk.item)


## Dev: fill the bowl, trough and pantry and ripen the garden.
func replenish() -> void:
	bowl.set_food(Items.cook(["carrot", "cabbage"]))
	trough.fill(1.0)
	for p in plots:
		p.set_state(GardenPlot.Stage.RIPE, 1.0, 0.6, Balance.PLOT_YIELD + Economy.lvl("garden"))
	while pantry and pantry.store({"kind": "veg", "veg": Items.VEG_KINDS[randi() % Items.VEG_KINDS.size()]}):
		pass


## A tool went over the edge: it is lost for a while (or until the tinker).
func lose_tool(item: Dictionary) -> void:
	var wait: float = Balance.TOOL_AUTO_RETURN_SECONDS * [1.0, 0.5, 0.12][clampi(Economy.lvl("tools"), 0, 2)]
	lost_tools.append({"item": item.duplicate(true), "left": wait})
	remark.emit("The %s tumbled off the island! The tinker at the tool rack can fetch it, or it'll turn up eventually." % Items.label(item))


func _return_tool(item: Dictionary) -> void:
	var it := item.duplicate(true)
	if it.get("kind", "") == "bucket":
		it["water"] = 0
	if it.get("kind", "") == "scoop":
		it["full"] = false
	var hv: Vector3 = it.get("home", L.TOOL_RACK)
	Pickup.spawn(_items_root, it, _ground(hv) + Vector3(0, 0.4, 0), resolver, hv)


# --- save --------------------------------------------------------------------------
func save_state() -> Dictionary:
	var plot_states := []
	for pl in plots:
		plot_states.append(pl.net_state())
	var drops := []
	for d in get_tree().get_nodes_in_group("droppings"):
		if not d.is_queued_for_deletion():
			drops.append({"pos": d.position, "size": d.size, "potty": d.in_potty})
	var tools := []
	for pk in _items_root.get_children():
		if pk is Pickup and not pk.is_queued_for_deletion():
			tools.append({"item": pk.item, "pos": pk.global_position, "home": pk.home})
	return {
		"plots": plot_states, "bowl": bowl.food, "trough": trough.level, "kitchen": kitchen.net_state(),
		"pantry": pantry.to_dict(), "bedding": bedding_dirt, "compost": compost, "droppings": drops,
		"items": tools, "lost": lost_tools.duplicate(true), "cart": cart.net_state(),
	}


func load_state(d: Dictionary) -> void:
	var ps: Array = d.get("plots", [])
	for i in mini(ps.size(), plots.size()):
		plots[i].net_apply(ps[i])
	bowl.set_food(d.get("bowl", {}))
	trough.level = float(d.get("trough", trough.level))
	trough.fill(0.0)
	var kd: Dictionary = d.get("kitchen", {})
	kitchen.ingredients.assign(kd.get("i", []))
	kitchen.meal = kd.get("m", {})
	kitchen.net_apply({"i": kitchen.ingredients, "m": kitchen.meal, "c": false})
	pantry.from_dict(d.get("pantry", {}))
	bedding_dirt = float(d.get("bedding", 0.0))
	compost = int(d.get("compost", 0))
	for dd: Dictionary in d.get("droppings", []):
		var dr := Dropping.new()
		dr.position = dd.get("pos", Vector3.ZERO)
		add_child(dr)
		dr.build(float(dd.get("size", 1.0)), bool(dd.get("potty", false)))
		NetSync.spawned(dr, "dropping", {"size": dr.size, "potty": dr.in_potty, "pos": dr.position, "rot": dr.rotation.y})
	if d.has("items"):
		for ch in _items_root.get_children():
			ch.queue_free()
		for it: Dictionary in d.get("items", []):
			Pickup.spawn(_items_root, it.get("item", {}), it.get("pos", Vector3.ZERO) + Vector3(0, 0.15, 0), resolver, it.get("home", Vector3.INF))
	lost_tools = (d.get("lost", []) as Array).duplicate(true)
	if d.has("cart"):
		cart.net_apply(d["cart"])
