class_name LifecycleBot
extends Node
## Command-line life-cycle smoke test (`-- --lifecycle[=<shots dir>]`):
## a bot gardener plays one whole cycle at accelerated simulation time:
## falls (egg and gardener), feeding and nesting the egg, hatching, garden,
## well, kitchen, bowl, trough, grooming, droppings, bedding, ball, commands
## with rewards, growth to full size, the farewell and a new egg. Prints a
## report and exits 0 when every phase was reached.

const L := preload("res://src/world/layout.gd")

var main: Node
var shots_dir := ""
var time_scale := 3.0
var _round := 0
var _checks := []
var _t0 := 0


func _ready() -> void:
	if shots_dir != "":
		DirAccess.make_dir_recursive_absolute(shots_dir)
	_run.call_deferred()


func _log(msg: String) -> void:
	print("[lifecycle %5.1fs] %s" % [(Time.get_ticks_msec() - _t0) / 1000.0, msg])


func _check(name: String, ok: bool, detail := "") -> void:
	_checks.append([name, ok])
	_log(("PASS " if ok else "FAIL ") + name + ("  (" + detail + ")" if detail != "" else ""))


func _shot(file: String) -> void:
	if shots_dir == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots_dir.path_join(file))
	_log("saved " + file)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _wait(sec: float) -> void:
	var t := 0.0
	while t < sec:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()


func _pl() -> Player:
	return main.player


# --- movement and interaction --------------------------------------------------
func _walk_to(target: Vector3, tol := 0.9, timeout := 25.0) -> bool:
	var pl := _pl()
	var nav: NavGrid = main.nav
	var path := nav.find_path(pl.global_position, target, false)
	if path.is_empty():
		path = PackedVector3Array([target])
	path[path.size() - 1] = Vector3(target.x, 0, target.z)
	var t := 0.0
	var stuck := 0.0
	var last := pl.global_position
	while t < timeout:
		var p := pl.global_position
		var flat_goal := Vector2(target.x - p.x, target.z - p.z)
		if flat_goal.length() < tol:
			pl.intent_move = Vector3.ZERO
			return true
		while path.size() > 1 and Vector2(path[0].x - p.x, path[0].z - p.z).length() < 0.45:
			path.remove_at(0)
		var wp := path[0]
		var d := Vector3(wp.x - p.x, 0, wp.z - p.z)
		pl.intent_move = d.normalized() if d.length() > 0.05 else Vector3.ZERO
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		if pl.global_position.distance_to(last) < 0.6 * dt:
			stuck += dt
			if stuck > 1.2:
				# sidestep and replan
				pl.intent_move = Vector3(-d.z, 0, d.x).normalized()
				await _wait(0.4)
				path = nav.find_path(pl.global_position, target, false)
				if path.is_empty():
					path = PackedVector3Array([target])
				stuck = 0.0
		else:
			stuck = 0.0
		last = pl.global_position
	pl.intent_move = Vector3.ZERO
	return false


func _interactable_near(pos: Vector3, owner_node: Node = null) -> Interactable:
	var best: Interactable = null
	var bd := INF
	for it: Interactable in get_tree().get_nodes_in_group("interactables"):
		if owner_node and it.get_parent() != owner_node:
			continue
		var d := Vector2(it.global_position.x - pos.x, it.global_position.z - pos.z).length()
		if d < bd:
			bd = d
			best = it
	return best


## Walks to an interactable and uses it if it offers an action. Returns the
## action performed ("" if none).
func _use(it: Interactable, expect := "") -> String:
	if it == null:
		return ""
	await _walk_to(it.global_position, maxf(0.6, it.radius * 0.6))
	await _frames(3)
	var a := it.get_action(_pl())
	if a == "" or a.begins_with("(") or (expect != "" and not a.containsn(expect)):
		_log("   no action at %s (got '%s')" % [it.get_parent().name, a])
		return ""
	var sys: InteractionSystem = main.interaction
	_pl().face_towards(it.global_position)
	if sys.focus_of(_pl()) == it:
		sys.interact(_pl())
	else:
		it.use(_pl())
	_log("   " + a)
	await _wait(0.3)
	while _pl().busy():
		await get_tree().physics_frame
	return a


func _pickup(kind: String) -> Pickup:
	for ch in main.homestead.items_root().get_children():
		if ch is Pickup and ch.item.get("kind", "") == kind and not ch.is_queued_for_deletion():
			return ch
	return null


func _take(kind: String) -> bool:
	if _pl().held.get("kind", "") == kind:
		return true
	await _drop()
	var p := _pickup(kind)
	if p == null:
		_log("   no %s lying around" % kind)
		return false
	var it := p.interactable
	await _use(it, "Pick up")
	return _pl().held.get("kind", "") == kind


func _drop() -> void:
	while _pl().busy():
		await get_tree().physics_frame
	if not _pl().held.is_empty():
		_pl().drop_item(main.homestead.items_root())
		await _wait(0.3)


# --- the run --------------------------------------------------------------------
func _run() -> void:
	_t0 = Time.get_ticks_msec()
	main.set_process(false)
	var life: LifeCycle = main.life
	await _wait(1.0)
	_check("nav grid built", main.nav.built)
	# 1. falls: the egg and the gardener tumble off and come back, once each
	var egg: Egg = main.egg
	egg.teleport_to(Vector3(0.5, 0.0, 12.9), false)
	egg.linear_velocity = Vector3(0, 0, 3.5)
	var t := 0.0
	while t < 12.0 and egg.recovery.state != FallRecovery.State.RETURNING:
		await _wait(0.1)
		t += 0.1
	_check("egg fell off the edge", egg.recovery.incidents == 1)
	while egg.recovery.is_busy() and t < 25.0:
		await _wait(0.2)
		t += 0.2
	_check("egg back on the island", not egg.recovery.is_busy() and L.inside_margin(egg.global_position.x, egg.global_position.z) > 1.5, "pos %s" % str(egg.global_position.snapped(Vector3.ONE * 0.1)))
	_check("egg fall penalised once", life.upbringing.falls.size() == 1)
	var pl := _pl()
	pl.global_position = Vector3(-0.3, 0.2, 12.6)
	pl.intent_move = Vector3(0, 0, 1)
	t = 0.0
	while t < 6.0 and not pl.recovery.is_busy():
		await _wait(0.1)
		t += 0.1
	pl.intent_move = Vector3.ZERO
	while pl.recovery.is_busy() and t < 25.0:
		await _wait(0.2)
		t += 0.2
	_check("gardener fell and returned", pl.recovery.incidents == 1 and not pl.recovery.is_busy())
	_check("gardener fall penalised once", life.upbringing.falls.size() == 2, "falls %d" % life.upbringing.falls.size())
	# 2. the egg: harvest, feed, warm, nest
	var carrot: GardenPlot = main.homestead.plots[0]
	await _use(carrot.get_node("Interactable"), "Harvest")
	_check("harvested a vegetable", _pl().held.get("kind", "") == "veg")
	var n0 := egg.incubation.nutrition
	await _use(egg.get_node("Interactable"), "Tuck")
	_check("fed the egg", egg.incubation.nutrition > n0)
	var dev := DevTools.new()
	dev.main = main
	add_child(dev)
	main.player.intent_move = Vector3.ZERO
	# warm it in the greenhouse, then keep it snug in the nest
	Balance.time_scale = 20.0
	var warm: bool = await dev._push_egg_to(Vector3(7.4, 0, -3.4), 0.7, 40.0)
	warm = warm and await dev._push_egg_to(L.GREENHOUSE + Vector3(0, 0, 0.3), 0.6, 30.0)
	_pl().intent_move = Vector3.ZERO
	t = 0.0
	while egg.temperature.temperature < 31.0 and t < 40.0:
		await _wait(0.5)
		t += 0.5
	_check("egg warmed in the greenhouse", egg.temperature.temperature >= 30.0, "%.1f C" % egg.temperature.temperature)
	await dev._push_egg_to(Vector3(7.4, 0, -3.0), 0.8, 30.0)
	await dev._push_egg_to(Vector3(1.5, 0, 0.5), 0.9, 40.0)
	var in_nest: bool = await dev._push_egg_to(Vector3(3.6, 0, 4.4), 0.6, 40.0)
	in_nest = in_nest and await dev._push_egg_to(L.NEST, 0.5, 30.0)
	_pl().intent_move = Vector3.ZERO
	_check("egg pushed into the nest", in_nest, "T %.1f C" % egg.temperature.temperature)
	await _shot("m01_egg_in_nest.png")
	t = 0.0
	while life.phase == "egg" and t < 240.0:
		await _wait(1.0)
		t += 1.0
		if not is_instance_valid(egg) or life.phase != "egg":
			break
		var inc := egg.incubation
		if int(t) % 5 == 0:
			_log("   egg %d%%  T=%.1f  nutrition %.2f comfort %.2f  eta %.0fs  %s" % [int(inc.progress * 100), egg.temperature.temperature, inc.nutrition, inc.comfort, inc.eta_seconds(), inc.limiting_reason(egg.temperature.temperature)])
		if inc.nutrition < 0.25 and _pl().held.is_empty():
			var rp: GardenPlot = main.homestead.ripe_plot(_pl().global_position)
			if rp:
				await _use(rp.get_node("Interactable"), "Harvest")
				if not is_instance_valid(egg) or life.phase != "egg":
					break
				await _use(egg.get_node("Interactable"), "Tuck")
		elif _pl().global_position.distance_to(egg.global_position) > 3.0:
			await _walk_to(egg.global_position, 1.6, 15.0)
		if int(t) % 4 == 0:
			_pl().request_listen()
		if inc.progress > 0.92 and shots_dir != "" and not has_meta("crack_shot"):
			set_meta("crack_shot", true)
			main.cam.follow = egg
			main.cam.distance = 5.0
			await _wait(0.6)
			await _shot("m02_cracks.png")
			main.cam.follow = _pl()
			main.cam.distance = 14.0
	Balance.time_scale = time_scale
	_check("incubation completed", life.phase != "egg", "after %ds" % int(t))
	if shots_dir != "":
		await _wait(3.9)
		await _shot("m03_hatching.png")
	while life.phase == "hatching":
		await _wait(0.2)
	var c: Creature = life.creature
	_check("hatched a creature", c != null and life.phase == "creature", "%s the %s, %s" % [c.creature_name, c.species_id, c.mind.trait_name] if c else "")
	if c == null:
		_finish()
		return
	await _shot("m04_hatchling.png")
	var manners0 := c.mind.manners()
	# 3. nurture, train and grow
	var ticks := 0
	var stages_shot := {}
	var did := {}
	t = 0.0
	while c.growth < Balance.STAGE_FULL and t < 1500.0:
		var t_start := Time.get_ticks_msec()
		ticks += 1
		await _train(c, did)
		await _chores(c, did)
		t += (Time.get_ticks_msec() - t_start) / 1000.0
		_log("   %s growth %.2f (%s) needs %s manners %.2f state %s" % [c.creature_name, c.growth, c.stage_name(), _needs_str(c), c.mind.manners(), c.state])
		var s := c.stage()
		if not stages_shot.has(s) and shots_dir != "":
			stages_shot[s] = true
			main.cam.follow = c
			main.cam.distance = 6.0 + c.height() * 2.5
			await _wait(1.0)
			await _shot("m05_stage_%d_%s.png" % [s, c.stage_name().to_lower().replace(" ", "_")])
			main.cam.follow = _pl()
			main.cam.distance = 14.0
	for k in ["bowl", "trough", "brush", "scoop", "bedding", "ball", "cook", "come", "rewarded"]:
		_check("activity: " + k, did.get(k, 0) > 0, "x%d" % did.get(k, 0))
	_check("creature grew up", c.stage() == 3, "growth %.2f" % c.growth)
	_check("learned behaviour improved", c.mind.manners() > manners0, "%.2f -> %.2f" % [manners0, c.mind.manners()])
	_log("   stats %s" % str(c.stats))
	# 4. farewell
	Balance.time_scale = 1.0
	var bell := _interactable_near(L.BELL)
	await _use(bell, "Ring")
	await _wait(0.5)
	await _use(bell, "goodbye")
	t = 0.0
	while life.phase == "creature" and t < 4.0:
		await _wait(0.2)
		t += 0.2
	_check("farewell started", life.phase == "farewell" or life.phase == "summary", life.phase)
	t = 0.0
	var shot_balloon := false
	while life.phase == "farewell" and t < 70.0:
		await _wait(0.5)
		t += 0.5
		if not shot_balloon and t > 14.0:
			shot_balloon = true
			await _shot("m06_balloon.png")
		if t > 22.0 and not has_meta("away_shot"):
			set_meta("away_shot", true)
			await _shot("m07_floating_away.png")
	_check("farewell finished with a summary", life.phase == "summary")
	var r := life.last_result()
	_log("   result: score %s stars %s points %s rank %s falls %s" % [r.get("total"), r.get("stars"), r.get("points"), r.get("rank"), r.get("falls")])
	_check("score includes fall penalty", int(r.get("fall_penalty", 0)) == Balance.FALL_PENALTY_EGG + Balance.FALL_PENALTY_PLAYER)
	await _wait(1.0)
	await _shot("m08_summary.png")
	# 5. another egg
	main.summary.visible = false
	life.request_new_egg()
	await _wait(0.5)
	_check("nest empty, cart open", life.phase == "empty" and main.homestead.cart.open_for_sale, life.phase)
	# buy the cheapest egg at the cart
	var cart: EggCart = main.homestead.cart
	var slot := cart.cheapest_slot()
	var acorns0: int = main.eco.acorns
	var cart_its: Array[Interactable] = []
	for ch in cart.get_children():
		if ch is Interactable:
			cart_its.append(ch)
	if slot >= 0 and slot < cart_its.size():
		await _use(cart_its[slot], "egg")
	await _wait(1.0)
	_check("new egg bought at the cart", life.phase == "egg" and life.egg != null and life.egg != egg, "%d -> %d acorns" % [acorns0, main.eco.acorns])
	t = 0.0
	while life.egg and life.egg.recovery.is_busy() and t < 20.0:
		await _wait(0.2)
		t += 0.2
	_check("new egg landed safely", life.egg != null and not life.egg.recovery.is_busy() and life.egg.global_position.y > -0.5)
	await _shot("m09_new_egg.png")
	_finish()


func _needs_str(c: Creature) -> String:
	var parts := []
	for n in CreatureNeeds.NAMES:
		parts.append("%s %.2f" % [n.substr(0, 3), c.needs.get_need(n)])
	return " ".join(parts)


func _bump(did: Dictionary, k: String) -> void:
	did[k] = did.get(k, 0) + 1


func _chores(c: Creature, did: Dictionary) -> void:
	var home: Homestead = main.homestead
	# every round: food in the bowl, water in the trough
	if not home.bowl.has_food():
		await _feed_bowl(c, did)
	if home.trough.level < 0.5:
		await _water_round(did, false)
	# then one other chore, in rotation
	_round += 1
	match _round % 6:
		0:
			for plot in home.plots:
				if plot.stage == GardenPlot.Stage.EMPTY:
					await _drop()
					await _use(plot.get_node("Interactable"), "Sow")
			await _water_round(did, true)
		1:
			if did.get("cook", 0) == 0 or c.needs.hunger < 0.5:
				await _cook_and_hand_feed(c, did)
		2:
			if c.needs.clean < 0.8 and not c.scripted and await _take("brush"):
				if (await _use(c.get_node("Interactable"), "Brush")) != "":
					_bump(did, "brush")
				await _drop()
		3:
			await _scoop(did)
		4:
			if home.bedding_dirt > 0.1:
				await _drop()
				await _use(_interactable_near(L.STRAW_STACK, home), "straw")
				if (await _use(_interactable_near(L.NEST, home), "Refresh")) != "":
					_bump(did, "bedding")
		5:
			await _scoop(did)


func _feed_bowl(c: Creature, did: Dictionary) -> void:
	var home: Homestead = main.homestead
	var ripe := home.ripe_plot(_pl().global_position)
	if ripe == null:
		return
	await _drop()
	await _use(ripe.get_node("Interactable"), "Harvest")
	if Items.is_food(_pl().held):
		if (await _use(home.bowl.get_node("Interactable"), "bowl")) != "":
			_bump(did, "bowl")
	elif _pl().held.is_empty():
		_log("   (the food was snatched: snatches %d)" % c.stats["snatches"])


func _cook_and_hand_feed(c: Creature, did: Dictionary) -> void:
	var home: Homestead = main.homestead
	var ripe := home.ripe_plot(_pl().global_position)
	if ripe == null:
		return
	await _drop()
	await _use(ripe.get_node("Interactable"), "Harvest")
	if not Items.is_food(_pl().held):
		return
	var k: Interactable = home.kitchen.get_node("Interactable")
	await _use(k, "Add")
	await _use(k, "Cook")
	await _wait(Balance.COOK_SECONDS + 0.4)
	if (await _use(k, "Take")) != "":
		_bump(did, "cook")
		if not c.scripted and (await _use(c.get_node("Interactable"), "Give")) != "":
			_bump(did, "hand_feed")
	await _drop()


func _water_round(did: Dictionary, plots_too: bool) -> void:
	var home: Homestead = main.homestead
	var thirsty_plots := home.plots.filter(func(p: GardenPlot) -> bool: return p.needs_water())
	if not await _take("bucket"):
		return
	await _use(_interactable_near(L.WELL, home), "Draw")
	await _wait(1.0)
	if home.trough.level < 0.6 and (await _use(home.trough.get_node("Interactable"), "trough")) != "":
		_bump(did, "trough")
	if plots_too:
		for p in thirsty_plots:
			if int(_pl().held.get("water", 0)) > 0:
				await _use(p.get_node("Interactable"), "Water")
	await _drop()


func _scoop(did: Dictionary) -> void:
	var home: Homestead = main.homestead
	var mess := get_tree().get_nodes_in_group("droppings")
	if mess.is_empty() or not await _take("scoop"):
		return
	var d: Node3D = mess[0]
	if is_instance_valid(d) and (await _use(d.get_node("Interactable"), "Scoop")) != "":
		_bump(did, "scoop")
		var target: Interactable = null
		for plot in home.plots:
			if plot.stage == GardenPlot.Stage.GROWING and not plot.fertile:
				target = plot.get_node("Interactable")
		if target == null:
			target = _interactable_near(L.COMPOST, home)
		await _use(target, "")
	await _drop()


func _train(c: Creature, did: Dictionary) -> void:
	if c.scripted:
		return
	# come + reward
	var before: int = c.stats["obeyed"]
	main.command_for(_pl(), "come")
	_bump(did, "come")
	var t := 0.0
	while t < 6.0 and c.state == "walk":
		await _wait(0.2)
		t += 0.2
	if c.stats["obeyed"] > before:
		await _walk_to(c.global_position, c.radius() + 1.0, 6.0)
		var r0: int = c.stats["rewarded"]
		main.pet_or_listen(_pl())
		await _wait(1.2)
		if c.stats["rewarded"] > r0:
			_bump(did, "rewarded")
	# play ball now and then
	if did.get("ball", 0) < 2 and c.needs.rest > 0.4:
		if await _take("ball"):
			_pl().face_towards(c.global_position)
			var p := _pl().drop_item(main.homestead.items_root())
			if p:
				c.notice_throw(p)
				_bump(did, "ball")
			await _wait(2.0)
	# bed when sleepy
	if c.needs.rest < 0.35:
		main.command_for(_pl(), "bed")
		await _wait(3.0)


func _finish() -> void:
	var failed := 0
	for ch in _checks:
		if not ch[1]:
			failed += 1
	print("[lifecycle] %d checks, %d failed (wall %.0f s)" % [_checks.size(), failed, (Time.get_ticks_msec() - _t0) / 1000.0])
	get_tree().quit(0 if failed == 0 else 1)
