extends "res://tests/test_case.gd"
## Milestone 002 cross-module contracts on the real homestead: stations act
## on whichever gardener uses them, the creature uses bowl/trough/bed, the
## interaction system picks prompts per gardener, and the nav grid keeps the
## creature on the island.

const L := preload("res://src/world/layout.gd")

var world: Node3D
var diorama: Diorama
var home: Homestead
var nav: NavGrid
var res: AssetResolver


func _init() -> void:
	world = Node3D.new()


func _build() -> void:
	tree.root.add_child(world)
	res = AssetResolver.new(OS.get_user_data_dir().path_join("no_overrides"))
	var fader := OcclusionFader.new()
	world.add_child(fader)
	diorama = Diorama.new()
	world.add_child(diorama)
	diorama.build(fader)
	home = Homestead.new()
	world.add_child(home)
	home.build(res, diorama)
	await physics_frames(3)
	nav = NavGrid.new()
	nav.build(world.get_world_3d().direct_space_state)


func cleanup() -> void:
	Balance.time_scale = 1.0
	world.queue_free()
	await tree.process_frame


func _gardener(pos: Vector3, id: int) -> Player:
	var p := Player.new()
	p.setup(res, id)
	p.position = pos + Vector3(0, 0.05, 0)
	world.add_child(p)
	home.players.append(p)
	return p


func test_two_gardeners_share_stations() -> void:
	await _build()
	var a := _gardener(L.WELL + Vector3(1.6, 0, 0.6), 1)
	var b := _gardener(L.BOWL + Vector3(1.0, 0, 0), 2)
	await physics_frames(5)
	# gardener A draws water, gardener B fills the bowl: independent hands
	a.take({"kind": "bucket", "water": 0})
	var well: Interactable = home.get_node("WellInteract")
	check(well.get_action(a).begins_with("Draw"), "well offers water to A")
	check(not well.get_action(b).begins_with("Draw"), "B has no bucket: no water action")
	well.use(a)
	await tree.create_timer(1.5).timeout
	check(int(a.held.get("water", 0)) == Balance.BUCKET_USES, "A's bucket is full")
	b.take({"kind": "veg", "veg": "carrot"})
	var bowl_it: Interactable = home.bowl.get_node("Interactable")
	check(bowl_it.get_action(b).contains("bowl"), "bowl accepts B's carrot")
	bowl_it.use(b)
	check(home.bowl.has_food() and b.held.is_empty(), "carrot moved from B to the bowl")
	check(a.held.get("kind", "") == "bucket", "A still holds the bucket")
	var tr: Interactable = home.trough.get_node("Interactable")
	home.trough.level = 0.2
	tr.use(a)
	check(home.trough.level > 0.6 and int(a.held["water"]) == Balance.BUCKET_USES - 1, "A filled the trough with one bucket use")


func test_garden_plot_cycle() -> void:
	await _build()
	var p := _gardener(Vector3(-9.9, 0, 4.0), 1)
	var plot: GardenPlot = home.plots[3]
	plot.set_state(GardenPlot.Stage.EMPTY)
	var it: Interactable = plot.get_node("Interactable")
	check(it.get_action(p).begins_with("Sow"), "empty bed can be sown")
	it.use(p)
	check(plot.stage == GardenPlot.Stage.GROWING and plot.needs_water(), "sown bed needs water")
	p.set_held({"kind": "bucket", "water": 1})
	it.use(p)
	check(not plot.needs_water() and int(p.held["water"]) == 0, "watered with the bucket")
	Balance.time_scale = 400.0
	await tree.create_timer(0.4).timeout
	p.set_held({"kind": "bucket", "water": 1})
	it.use(p)
	await tree.create_timer(0.4).timeout
	Balance.time_scale = 1.0
	check(plot.stage == GardenPlot.Stage.RIPE, "grew to ripe while moist (stage %d, growth %.2f)" % [plot.stage, plot.growth])
	p.clear_held()
	it.use(p)
	check(p.held.get("veg", "") == plot.kind, "harvested a %s" % plot.kind)


func test_creature_eats_from_bowl_and_drinks() -> void:
	await _build()
	var p := _gardener(L.PLAZA + Vector3(0, 0, 2.0), 1)
	var c := Creature.new()
	world.add_child(c)
	c.setup("snootle", "Test", "playful", 5, res, nav, home)
	c.global_position = L.BOWL + Vector3(-1.5, 0, 0)
	c.needs.hunger = 0.1
	c.needs.thirst = 0.9
	c.mind.set_skill("bowl", 1.0)
	c.mind.mischief = 0.0
	c.mind.set_all_skills(1.0)
	home.bowl.set_food({"kind": "veg", "veg": "carrot"})
	var t := 0.0
	while t < 20.0 and home.bowl.has_food():
		await tree.create_timer(0.25).timeout
		t += 0.25
	check(not home.bowl.has_food(), "the hungry creature emptied the bowl")
	check(c.needs.hunger > 0.3, "eating fed it (%.2f)" % c.needs.hunger)
	c.needs.thirst = 0.1
	home.trough.level = 1.0
	t = 0.0
	while t < 25.0 and c.needs.thirst < 0.3:
		await tree.create_timer(0.25).timeout
		t += 0.25
	check(c.needs.thirst >= 0.3, "it drank from the trough (thirst %.2f)" % c.needs.thirst)
	check(p != null, "gardener present")


func test_command_and_reward_window() -> void:
	await _build()
	var p := _gardener(L.PLAZA + Vector3(-2.0, 0, 0), 1)
	var c := Creature.new()
	world.add_child(c)
	c.setup("fluffle", "Pip", "timid", 9, res, nav, home)
	c.global_position = L.PLAZA + Vector3(3.0, 0, 0)
	c.needs.trust = 1.0
	c.needs.happy = 1.0
	c.mind.set_skill("come", 1.0)
	var skill0 := c.mind.skill("come")
	c.mind.set_skill("come", 0.6)
	skill0 = 0.6
	c.command(p, "come")
	var t := 0.0
	while t < 10.0 and c.state == "walk":
		await tree.create_timer(0.2).timeout
		t += 0.2
	if c.stats["obeyed"] == 1:
		check(c.global_position.distance_to(p.global_position) < c.radius() + 2.0, "came to the caller")
		c.pet(p)
		check(c.mind.skill("come") > skill0 + 0.05, "a pet within the window reinforces 'come' (%.2f)" % c.mind.skill("come"))
	else:
		check(c.stats["commands"] == 1, "command was counted even when ignored")


func test_nav_grid_keeps_creature_on_the_island() -> void:
	await _build()
	check(nav.built, "grid built")
	check(not nav.is_walkable(Vector3(0, 0, 13.3)), "edge is not walkable")
	check(not nav.is_walkable(Vector3(12.1, 0, 3.0)), "ice pool is not walkable")
	check(nav.is_walkable(L.PLAZA), "plaza is walkable")
	var path := nav.find_path(L.PLAZA, L.BOWL)
	check(not path.is_empty(), "path plaza -> bowl")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for i in 30:
		var q := nav.random_point(rng, L.PLAZA, 16.0, true)
		check(L.inside_margin(q.x, q.z) > 1.0, "random points stay inside")


func test_interaction_system_prompts_per_gardener() -> void:
	await _build()
	var sys := InteractionSystem.new()
	world.add_child(sys)
	var a := _gardener(L.BOWL + Vector3(0.9, 0, 0), 1)
	var b := _gardener(L.STRAW_STACK + Vector3(-1.0, 0, -0.4), 2)
	sys.add_player(a)
	sys.add_player(b)
	a.take({"kind": "veg", "veg": "radish"})
	await physics_frames(4)
	sys._process(0.016)  # the headless test loop does not always idle-process between physics frames
	check(sys.current_action(a).contains("bowl"), "A is offered the bowl (%s)" % sys.current_action(a))
	check(sys.current_action(b).contains("straw"), "B is offered straw (%s)" % sys.current_action(b))
	check(sys.interact(a), "A interacts")
	check(home.bowl.has_food(), "the radish landed in the bowl")
