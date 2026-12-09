class_name DevTools
extends Node
## Developer helpers, enabled only by command-line user arguments:
##   -- --shots=<dir>    scripted camera tour that saves screenshots, then quits
##   -- --autoplay       a bot pushes the egg through every station and back
##                       (physics/integration smoke test), prints a report, quits
##   -- --view=x,z,dist,yaw,pitch,file.png   one screenshot from a given view
##                       (add --upgrades=max to show every homestead upgrade,
##                        --hud to keep the interface, --wait=N to wait N s first)

var main: Node
var shots_dir := ""
var autoplay := false
var view_spec := ""


static func maybe_create(main_node: Node) -> DevTools:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--shots="):
			var d := DevTools.new()
			d.main = main_node
			d.shots_dir = a.trim_prefix("--shots=")
			return d
		if a.begins_with("--view="):
			var d3 := DevTools.new()
			d3.main = main_node
			d3.view_spec = a.trim_prefix("--view=")
			return d3
		if a == "--autoplay":
			var d2 := DevTools.new()
			d2.main = main_node
			d2.autoplay = true
			return d2
	return null


func _ready() -> void:
	if shots_dir != "":
		DirAccess.make_dir_recursive_absolute(shots_dir)
		_tour.call_deferred()
	elif autoplay:
		_autoplay.call_deferred()
	elif view_spec != "":
		_single_view.call_deferred()


func _single_view() -> void:
	var v := view_spec.split(",")
	shots_dir = v[5].get_base_dir()
	var args := OS.get_cmdline_user_args()
	main.hud.visible = "--hud" in args
	main.interaction.prompts_visible = "--hud" in args
	for a in args:
		if a.begins_with("--wait="):
			await _wait(float(a.trim_prefix("--wait=")))
	if "--upgrades=max" in args:
		for id: String in Balance.UPGRADE_COSTS:
			main.eco.set_level(id, main.eco.max_level(id))
	await _wait(1.0)
	_view(Vector3(float(v[0]), 0.0, float(v[1])), float(v[2]), float(v[3]), float(v[4]))
	await _wait(2.0)
	await _shot(v[5].get_file())
	get_tree().quit()


func _shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(shots_dir.path_join(file))
	print("saved ", file)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _view(target: Vector3, dist: float, yaw_deg: float, pitch_deg: float) -> void:
	var cam: OrbitCamera = main.cam
	var marker := Node3D.new()
	main.add_child(marker)
	marker.global_position = target
	cam.follow = marker
	cam.secondary = null
	cam.distance = dist
	cam.yaw = deg_to_rad(yaw_deg)
	cam.pitch = deg_to_rad(pitch_deg)
	cam.snap()


func _place_egg(p: Vector3, temp: float) -> void:
	var egg: Egg = main.egg
	egg.teleport_to(p)
	egg.temperature.temperature = temp


func _tour() -> void:
	var L := DioramaLayout
	main.hud.visible = false
	await _wait(1.0)
	_view(Vector3(0, -0.5, 0.5), 38.0, -25.0, 40.0)
	await _wait(2.5)
	await _shot("01_overview.png")
	_view(Vector3(0, -0.5, 0.5), 34.0, 145.0, 34.0)
	await _wait(1.5)
	await _shot("02_overview_back.png")
	# plaza with the gardener next to the egg
	main.player.global_position = Vector3(0.0, 0.05, 3.2)
	_place_egg(Vector3(1.0, 0, 2.0), 18.0)
	await _wait(1.5)
	main.hud.visible = true
	_view(Vector3(0.4, 0.5, 2.4), 9.0, -15.0, 32.0)
	await _wait(1.5)
	await _shot("03_gardener_and_egg.png")
	main.hud.visible = false
	# greenhouse
	_place_egg(L.GREENHOUSE + Vector3(0.2, 0, 0.4), 34.0)
	main.player.global_position = L.GREENHOUSE + Vector3(-0.3, 0.05, 2.9)
	await _wait(1.5)
	_view(L.GREENHOUSE + Vector3(0, 0.6, 0.6), 11.0, -25.0, 34.0)
	await _wait(1.5)
	await _shot("04_greenhouse.png")
	# nest
	_place_egg(L.NEST, 24.0)
	main.player.global_position = L.NEST + Vector3(-2.0, 0.05, -1.6)
	await _wait(2.0)
	_view(L.NEST + Vector3(0, 0.3, 0), 8.5, -35.0, 38.0)
	await _wait(1.5)
	await _shot("05_nest.png")
	# ice bath
	_place_egg(Vector3(12.0, 0, 3.0), 3.0)
	main.player.global_position = Vector3(8.0, 0.05, 2.2)
	await _wait(0.6)
	_view(Vector3(11.2, 0.0, 3.0), 8.5, -20.0, 40.0)
	await _wait(0.9)
	await _shot("06_ice_bath.png")
	# garden + cottage + well
	main.player.global_position = Vector3(-6.0, 0.05, 4.6)
	_view(L.GARDEN + Vector3(0.5, 0.3, 0), 11.0, 20.0, 38.0)
	await _wait(1.5)
	await _shot("07_garden.png")
	main.player.global_position = L.COTTAGE + Vector3(0.8, 0.05, 3.4)
	_view(L.COTTAGE + Vector3(0.5, 1.0, 1.5), 12.0, 15.0, 28.0)
	await _wait(1.5)
	await _shot("08_cottage.png")
	_view(L.WELL + Vector3(0, 0.8, 0), 6.5, -30.0, 30.0)
	await _wait(1.5)
	await _shot("09_well.png")
	# frosty egg fresh out of the ice bath
	_place_egg(Vector3(7.2, 0, 2.6), 2.0)
	main.player.global_position = Vector3(6.4, 0.05, 1.4)
	await _wait(1.5)
	main.egg.temperature.temperature = 2.0
	_view(Vector3(7.0, 0.5, 2.4), 4.6, -30.0, 26.0)
	await _wait(0.8)
	await _shot("11_frosty_egg.png")
	# pushing close-up, seen from the side
	_place_egg(Vector3(-1.4, 0, 0.6), 18.0)
	await _wait(1.2)
	main.player.global_position = main.egg.global_position + Vector3(-1.2, 0, 0.0)
	main.player.global_position.y = 0.05
	main.set_process(false)
	_view(Vector3(-0.6, 0.4, 0.6), 6.0, -5.0, 20.0)
	for i in 110:
		var to_egg: Vector3 = main.egg.global_position - main.player.global_position
		to_egg.y = 0
		main.player.intent_move = (Vector3(1, 0, 0) * 0.8 + to_egg.normalized() * 0.3).normalized()
		main.cam.follow.global_position = main.player.global_position.lerp(main.egg.global_position, 0.5) + Vector3(0, 0.3, 0)
		await get_tree().physics_frame
	await _shot("10_pushing.png")
	main.player.intent_move = Vector3.ZERO
	main.set_process(true)
	await _tour_life()
	get_tree().quit()


## Milestone 002: incubation, hatching, life stages, farewell, summary, menu.
func _tour_life() -> void:
	var L := DioramaLayout
	var life: LifeCycle = main.life
	var pl: Player = main.player
	# a warm, fed egg in the nest with the egg card and a prompt
	_place_egg(L.NEST, 31.0)
	main.egg.incubation.progress = 0.58
	main.egg.incubation.nutrition = 0.4
	pl.global_position = L.NEST + Vector3(-1.5, 0.05, -1.0)
	pl.take({"kind": "veg", "veg": "carrot"})
	await _wait(1.5)
	pl.face_towards(main.egg.global_position)
	main.hud.visible = true
	_view(L.NEST + Vector3(-0.5, 0.4, -0.3), 7.5, -40.0, 34.0)
	await _wait(1.5)
	await _shot("12_egg_card_and_prompt.png")
	pl.drop_item(main.homestead.items_root())
	# nearly there: cracks
	main.egg.incubation.progress = 0.97
	await _wait(1.0)
	_view(main.egg.global_position + Vector3(0, 0.5, 0), 5.6, -35.0, 30.0)
	main.hud.visible = false
	await _wait(1.5)
	await _shot("13_cracking_egg.png")
	# hatching
	life.next_species = "fluffle"
	life.dev_complete_incubation()
	var t := 0.0
	while life.phase == "egg" and t < 5.0:
		await _wait(0.1)
		t += 0.1
	_view(L.NEST + Vector3(0, 0.5, 0), 5.5, -30.0, 24.0)
	await _wait(3.6)
	await _shot("14_hatching.png")
	t = 0.0
	while life.phase != "creature" and t < 15.0:
		await _wait(0.2)
		t += 0.2
	var c: Creature = life.creature
	if c == null:
		print("tour: no creature")
		return
	c.scripted = true
	await _wait(1.0)
	main.hud.visible = true
	main.interaction.prompts_visible = false
	_view(c.global_position + Vector3(0, 0.3, 0), 4.0, -25.0, 34.0)
	await _wait(1.5)
	await _shot("15_hatchling.png")
	main.interaction.prompts_visible = true
	main.hud.visible = false
	# the kitchen and the bowl
	pl.global_position = L.KITCHEN + Vector3(1.4, 0.05, 0.6)
	pl.take(Items.cook(["carrot", "lettuce"]))
	_view(L.KITCHEN + Vector3(0.6, 0.6, 0.3), 6.0, 60.0, 30.0)
	await _wait(1.5)
	await _shot("16_kitchen.png")
	pl.drop_item(main.homestead.items_root())
	main.homestead.bowl.set_food({"kind": "veg", "veg": "lettuce"})
	main.homestead.trough.fill(1.0)
	c.global_position = main.homestead.bowl.approach_point(L.NEST)
	c.script_pose("eat")
	pl.global_position = L.BOWL + Vector3(-1.6, 0.05, -1.0)
	_view(L.BOWL + Vector3(0, 0.3, 0.6), 5.0, -20.0, 28.0)
	await _wait(1.5)
	await _shot("17_bowl_and_trough.png")
	# life stages, next to the cottage for scale
	var stage_names := ["18_juvenile.png", "19_adult.png", "20_fully_grown.png"]
	for i in 3:
		life.dev_advance_stage()
		c.global_position = Vector3(-4.2, 0, 1.6)
		c.script_pose("happy" if i < 2 else "idle")
		pl.global_position = Vector3(-2.6, 0.05, 2.4)
		pl.face_towards(c.global_position)
		await _wait(1.0)
		_view(c.global_position + Vector3(0.6, c.height() * 0.45, 0), 5.0 + c.height() * 2.2, -20.0, 22.0)
		await _wait(2.0)
		await _shot(stage_names[i])
	# farewell (the game frames it with its own camera)
	c.scripted = false
	main.cam.follow = pl
	life.start_farewell(pl)
	t = 0.0
	while life.phase == "farewell" and not (c.get_parent() is Balloon) and t < 40.0:
		await _wait(0.2)
		t += 0.2
	await _wait(1.6)
	await _shot("21_balloon_farewell.png")
	var shot_away := false
	t = 0.0
	while life.phase == "farewell" and t < 60.0:
		await _wait(0.25)
		t += 0.25
		if not shot_away and is_instance_valid(c) and c.get_parent() is Node3D and (c.get_parent() as Node3D).global_position.y > 9.0:
			shot_away = true
			await _shot("22_floating_away.png")
	main.hud.visible = true
	await _wait(1.0)
	await _shot("23_summary.png")
	# a new egg drops in
	main.summary.visible = false
	life.request_new_egg()
	await _wait(0.4)
	main.cam.follow = life.egg
	main.cam.distance = 13.0
	main.cam.pitch = deg_to_rad(14.0)
	main.cam.snap()
	await _wait(0.4)
	await _shot("24_new_egg_parachute.png")
	# settings menu
	main.menu.open()
	main.menu.show_page("settings")
	await _wait(0.5)
	await _shot("25_settings_menu.png")
	main.menu.close()


# ------------------------------------------------------------ autoplay bot
## Steers the gardener behind the egg and pushes it toward `target`.
## Returns true when the egg centre is within `tol` metres of it.
func _push_egg_to(target: Vector3, tol: float, timeout: float) -> bool:
	var egg: Egg = main.egg
	var pl: Player = main.player
	var t := 0.0
	while t < timeout:
		var e := egg.global_position
		var to_t := Vector3(target.x - e.x, 0, target.z - e.z)
		if to_t.length() < tol:
			pl.intent_move = Vector3.ZERO
			return true
		var d := to_t.normalized()
		var behind := e - d * (Egg.RADIUS + 0.55)
		var p := pl.global_position
		var to_b := Vector3(behind.x - p.x, 0, behind.z - p.z)
		var to_e := Vector3(e.x - p.x, 0, e.z - p.z)
		var intent := Vector3.ZERO
		if to_b.length() > 0.45:
			intent = to_b.normalized()
			# walk around the egg instead of through it
			if to_e.length() < Egg.RADIUS + 0.9 and to_e.normalized().dot(intent) > 0.3:
				var side := Vector3(-to_e.z, 0, to_e.x).normalized()
				if side.dot(to_b) < 0:
					side = -side
				intent = (side + intent * 0.3).normalized()
		else:
			# push, aiming slightly to correct lateral drift
			var lateral := Vector3(e.x - p.x, 0, e.z - p.z).normalized()
			intent = (d * 0.8 + lateral * 0.4).normalized()
		pl.intent_move = intent
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	pl.intent_move = Vector3.ZERO
	return false


func _wait_temp(sec: float) -> void:
	var t := 0.0
	while t < sec:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()


func _log(msg: String) -> void:
	var egg: Egg = main.egg
	print("[autoplay] %-34s egg=(%.1f, %.2f, %.1f) T=%.1f C  zone=%s" % [msg, egg.global_position.x, egg.global_position.y, egg.global_position.z, egg.temperature.temperature, egg.temperature.influence])


func _autoplay() -> void:
	main.set_process(false)  # the bot owns the intent
	var L := DioramaLayout
	var gh := L.GREENHOUSE
	var legs := [
		["to greenhouse door", Vector3(7.4, 0, -3.4), 0.7, 40.0, 0.0],
		["into greenhouse", gh + Vector3(0, 0, 0.3), 0.6, 30.0, 25.0],
		["out of greenhouse", Vector3(7.4, 0, -3.0), 0.8, 30.0, 0.0],
		["to plaza", Vector3(1.5, 0, 0.5), 0.9, 40.0, 0.0],
		["to nest mouth", Vector3(3.6, 0, 4.4), 0.6, 30.0, 0.0],
		["into nest", L.NEST, 0.5, 25.0, 25.0],
		["out of nest", Vector3(3.4, 0, 3.6), 0.7, 25.0, 0.0],
		["to ice chute", Vector3(7.8, 0, 3.0), 0.7, 40.0, 0.0],
		["into ice bath", Vector3(12.0, 0, 3.0), 0.7, 30.0, 25.0],
		["up the slipway", Vector3(7.6, 0, 3.0), 0.8, 40.0, 0.0],
		["back to plaza", Vector3(1.0, 0, 1.5), 0.9, 40.0, 30.0],
	]
	var ok := 0
	var t0 := Time.get_ticks_msec()
	_log("start")
	for leg in legs:
		var reached: bool = await _push_egg_to(leg[1], leg[2], leg[3])
		_log(("OK   " if reached else "FAIL ") + str(leg[0]))
		if reached:
			ok += 1
		if leg[4] > 0.0:
			await _wait_temp(leg[4])
			_log("     after %ds there" % int(leg[4]))
	print("[autoplay] legs reached: %d/%d (wall %.0f s)" % [ok, legs.size(), (Time.get_ticks_msec() - t0) / 1000.0])
	get_tree().quit(0 if ok == legs.size() else 1)
