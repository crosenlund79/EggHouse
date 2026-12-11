class_name ExpoBot
extends Node
## Milestone 004 expedition smoke test (`-- --expobot[=<shots dir>]`):
## raises a creature to adulthood, flies to every destination (bringing it
## along to the woods), talks to the locals, searches every discovery spot,
## watches the wildlife, greets animals, starts a family with a wild
## creature, meets a released creature again, flies home and checks the bag
## was unpacked, wakes a bred egg from the shelf and hatches it, swaps every
## kind of special egg through the shelf (no loss, no duplicates) and opens
## the new scrapbook sections, map and bag. Prints PASS/FAIL lines and
## exits 0 when every check passed. With a shots dir (and a display) it
## also saves screenshots of each place, find, special egg and hybrid.

var main: Node
var shots_dir := ""
var _checks := []
var _t0 := 0
var _marker: Node3D
var _saved_focus: Array[Node3D] = []


func _ready() -> void:
	if shots_dir != "":
		DirAccess.make_dir_recursive_absolute(shots_dir)
	_run.call_deferred()


func _log(msg: String) -> void:
	print("[expobot %5.1fs] %s" % [(Time.get_ticks_msec() - _t0) / 1000.0, msg])


func _check(name: String, ok: bool, detail := "") -> void:
	_checks.append([name, ok])
	_log(("PASS " if ok else "FAIL ") + name + ("  (" + detail + ")" if detail != "" else ""))


func _shot(file: String) -> void:
	if shots_dir == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots_dir.path_join(file))
	_log("saved " + file)


func _wait(sec: float) -> void:
	var t := 0.0
	while t < sec:
		await get_tree().process_frame
		t += get_process_delta_time()


func _until(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return bool(cond.call())


func _pl() -> Player:
	return main.player


func _expo() -> Expedition:
	return main.expo


func _col() -> Collection:
	return main.expo.collection


func _view(target: Vector3, dist: float, yaw_deg: float, pitch_deg: float) -> void:
	var cam: OrbitCamera = main.cam
	_drop_marker()
	var marker := Node3D.new()
	main.add_child(marker)
	marker.global_position = target
	_marker = marker
	# scenery in front of the view's subject fades, as it does for the gardeners
	if _saved_focus.is_empty():
		_saved_focus = main.fader.focus_nodes.duplicate()
	main.fader.focus_nodes.assign([marker])
	cam.follow = marker
	cam.secondary = null
	cam.distance = dist
	cam.yaw = deg_to_rad(yaw_deg)
	cam.pitch = deg_to_rad(pitch_deg)
	cam.snap()
	await _wait(0.4)


## The camera keeps looking at the last view's marker until the next view
## or until it follows the gardener again.
## A camera yaw (degrees) that looks at `subject` from behind the gardener,
## turned a little so the gardener doesn't hide it: the gardener just walked
## up, so that side is usually clear of scenery.
func _yaw_over_shoulder(subject: Vector3, turn := 25.0) -> float:
	var d := _pl().global_position - subject
	return rad_to_deg(atan2(d.x, d.z)) + turn


func _drop_marker() -> void:
	if _marker and is_instance_valid(_marker):
		_marker.queue_free()
	_marker = null
	if not _saved_focus.is_empty():
		main.fader.focus_nodes.assign(_saved_focus.filter(func(n: Node3D) -> bool: return is_instance_valid(n)))
		_saved_focus = []


func _follow_player() -> void:
	var cam: OrbitCamera = main.cam
	_drop_marker()
	cam.follow = _pl()
	cam.distance = 14.0
	cam.pitch = deg_to_rad(42.0)


## Steps beside a thing and uses its interactable (as pressing E would).
func _use(owner_node: Node3D, expect := "") -> String:
	var it: Interactable = null
	for ch in owner_node.get_children():
		if ch is Interactable:
			it = ch
	if it == null:
		return ""
	var pl := _pl()
	var from := it.global_position
	var away := (pl.global_position - from)
	away.y = 0.0
	away = away.normalized() if away.length() > 0.1 else Vector3(0, 0, 1)
	var stand := from + away * maxf(0.7, it.radius * 0.55)
	var w: DestinationWorld = _expo().world
	pl.global_position = (w.ground(stand.x, stand.z) if w else Vector3(stand.x, 0.0, stand.z)) + Vector3(0, 0.1, 0)
	pl.velocity = Vector3.ZERO
	await _wait(0.15)
	var a := it.get_action(pl)
	if a == "" or a.begins_with("(") or (expect != "" and not a.containsn(expect)):
		_log("   no action at %s (got '%s')" % [owner_node.name, a])
		return ""
	pl.face_towards(it.global_position)
	Net.actor = pl
	it.use(pl)
	Net.actor = null
	_log("   " + a)
	await _wait(0.4)
	return a


# --- the run ---------------------------------------------------------------------------------
func _run() -> void:
	_t0 = Time.get_ticks_msec()
	main.set_process(false)
	var life: LifeCycle = main.life
	await _wait(1.5)
	if shots_dir != "" and main.hud._help.visible:
		main.hud.toggle_help()  # cleaner screenshots
	_check("woods open, hollow still a mystery", _col().is_unlocked("woods") and not _col().is_unlocked("hollow"))
	life.dev_complete_incubation()
	await _until(func() -> bool: return life.phase == "creature" and life.creature != null, 40.0)
	life.dev_skip_to_full_growth()
	await _wait(1.0)
	_check("grown creature can come along", not _expo().companion_info().is_empty())
	await _shots_home()
	# 1. the woods, with our creature
	await _trip("woods", true)
	await _breed()
	await _return_home()
	# errands unlock the other places (the real quests are covered by unit tests)
	_expo().dev_complete_quests()
	var all_open := true
	for d: String in Destinations.IDS:
		all_open = all_open and _col().is_unlocked(d)
	_check("errand rewards unlock every destination", all_open)
	# 2. a reunion in the hollow
	main.scrapbook.add_entry({"name": "Bramblewick", "species": "snootle", "trait": "playful", "seed": 42, "score": 80, "stars": 4, "height": 2.2, "date": "2026-01-01"})
	_expo().force_reunion = true
	await _trip("hollow", false)
	await _reunion()
	await _return_home()
	await _trip("caverns", true)
	await _return_home()
	await _trip("village", false)
	await _village_trade()
	await _return_home()
	await _shelf_and_hatch()
	await _egg_gallery()
	await _panels()
	_finish()


func _shots_home() -> void:
	if shots_dir == "":
		return
	var props: ExpeditionProps = main.props
	await _view(ExpeditionProps.STATION + Vector3(0, 1.0, 0), 10.0, -15.0, 30.0)
	await _shot("home_balloon_station.png")
	await _view(ExpeditionProps.SHELF + Vector3(-0.8, 0.8, 0.2), 8.0, 60.0, 28.0)
	await _shot("home_shelf_cabinet.png")
	await _view(ExpeditionProps.BED + Vector3(0, 0.3, 0), 7.0, 20.0, 38.0)
	await _shot("home_curiosity_bed.png")
	_follow_player()
	if props == null:
		_log("no props")


func _trip(d: String, bring: bool) -> void:
	var expo := _expo()
	var c: Creature = main.life.creature
	_log("--- flying to %s%s" % [d, " with our creature" if bring else ""])
	expo.begin_travel(d, bring)
	var ok := await _until(func() -> bool: return expo.dest == d and expo.world != null, 15.0)
	_check("travelled to " + d, ok)
	if not ok:
		return
	_check("homestead paused while away (%s)" % d, not main.diorama.visible and (c == null or c.process_mode == Node.PROCESS_MODE_DISABLED))
	_check("only the destination is loaded (%s)" % d, main.get_children().filter(func(n: Node) -> bool: return n is DestinationWorld).size() == 1)
	if bring:
		_check("companion came along", expo.companion != null)
	await _wait(2.5)
	await _shot("dest_%s.png" % d)
	var w := expo.world
	await _view(Vector3(0, 0, -2.5), 27.0, -18.0, 56.0)
	await _shot("dest_%s_wide.png" % d)
	_follow_player()
	# the locals
	for n: Npc in expo.npcs.values():
		await _use(n, "Talk")
		await _wait(0.6)
	_check("errand offered by a local (%s)" % d, expo.npcs.is_empty() or _active_or_done() > 0)
	if not expo.npcs.is_empty():
		var npc: Npc = expo.npcs.values()[0]
		await _use(npc, "Talk")
		await _view(npc.global_position + Vector3(0, 0.6, 0), 6.0, _yaw_over_shoulder(npc.global_position), 30.0)
		await _shot("npc_%s.png" % d)
		_follow_player()
	# discoveries
	var before := _col().bag_size()
	var searched := 0
	var first := true
	for s: DiscoverySpot in expo.spots.duplicate():
		if s.found:
			continue
		var a := await _use(s)
		if a != "":
			searched += 1
			if first or s.egg_kind != "":
				await _wait(0.35)
				await _view(s.global_position, 6.0, -15.0, 35.0)
				await _shot("find_%s%s.png" % [d, "_egg" if s.egg_kind != "" else ""])
				_follow_player()
				first = false
	var all_found := expo.spots.all(func(s: DiscoverySpot) -> bool: return s.found)
	_check("searched every discovery spot in %s" % d, searched > 0 and all_found, "%d spots" % searched)
	_check("finds went into the shared bag (%s)" % d, _col().bag_size() > before, "%d -> %d" % [before, _col().bag_size()])
	# wildlife lives its own life
	var starts := {}
	for wc: WildCreature in expo.wilds:
		starts[wc] = wc.global_position
	# animals eat or doze for up to ten seconds, so watch a while
	var moved := 0
	var waited := 0.0
	while moved == 0 and waited < 15.0:
		await _wait(0.5)
		waited += 0.5
		for wc: WildCreature in starts:
			if is_instance_valid(wc) and wc.global_position.distance_to(starts[wc]) > 0.4:
				moved += 1
	_check("wild animals wander about (%s)" % d, moved > 0, "%d of %d moved" % [moved, starts.size()])
	for wc: WildCreature in expo.wilds:
		if not wc.critter and wc.reunion.is_empty():
			var t0 := wc.trust
			await _use(wc)
			_check("a gentle greeting builds trust (%s)" % d, wc.trust > t0, "%.2f -> %.2f" % [t0, wc.trust])
			await _view(wc.global_position, 6.5, 25.0, 30.0)
			await _shot("wild_%s.png" % d)
			_follow_player()
			break
	for wc: WildCreature in expo.wilds:
		if wc.critter:
			await _view(wc.global_position, 4.5, -30.0, 28.0)
			await _shot("critter_%s.png" % d)
			_follow_player()
			break


func _active_or_done() -> int:
	return _col().quests.size()


func _breed() -> void:
	var expo := _expo()
	var eggs := _col().bag_eggs.size()
	expo.dev_spawn_wild("moomph")
	await _wait(0.5)
	expo.dev_trigger_breeding()
	await _wait(3.2)
	if expo.companion:
		await _view(expo.companion.global_position + Vector3(0, 0.6, 0), 8.5, 35.0, 60.0)
		await _shot("breeding_encounter.png")
		_follow_player()
	await _until(func() -> bool: return _col().bag_eggs.size() > eggs, 12.0)
	_check("a family egg after a happy encounter", _col().bag_eggs.size() > eggs)
	if _col().bag_eggs.size() > eggs:
		var rec: Dictionary = _col().bag_eggs[-1]
		_check("family egg holds a predefined breed", str(rec.get("species", "")) in Species.all_ids(), str(rec.get("species", "")))
		_check("breeding knowledge recorded", not _col().know.is_empty())


func _reunion() -> void:
	var expo := _expo()
	var old: WildCreature = null
	for wc: WildCreature in expo.wilds:
		if not wc.reunion.is_empty():
			old = wc
	_check("a released creature turned up for a reunion", old != null)
	if old == null:
		return
	await _use(old, "hello")
	_check("the reunion is recorded", int(_col().reunions.get("Bramblewick", 0)) == 1)
	await _view(old.global_position + Vector3(0, 0.8, 0), 6.5, _yaw_over_shoulder(old.global_position), 24.0)
	await _shot("reunion.png")
	_follow_player()


func _village_trade() -> void:
	var expo := _expo()
	for n: Npc in expo.npcs.values():
		if n.npc_id == "mabel":
			main.eco.earn(30, "dev")
			var before := _col().bag_size()
			await _use(n, "Mabel")
			await _use(n, "Mabel")
			_log("   bag %d -> %d after visiting Mabel" % [before, _col().bag_size()])


func _return_home() -> void:
	var expo := _expo()
	var bag_items := 0
	for id: String in _col().bag:
		bag_items += int(_col().bag[id])
	var home_before := 0
	for id: String in _col().items:
		home_before += int(_col().items[id])
	var shelf_before := _col().eggs.size()
	var bag_eggs := _col().bag_eggs.size()
	expo.begin_return()
	var ok := await _until(func() -> bool: return expo.dest == "" and not Expedition.away, 10.0)
	_check("flew home", ok)
	await _wait(1.0)
	var c: Creature = main.life.creature
	_check("homestead resumed", main.diorama.visible and (c == null or c.process_mode != Node.PROCESS_MODE_DISABLED))
	var home_after := 0
	for id: String in _col().items:
		home_after += int(_col().items[id])
	# seeds can be sown, treats shared: count only what was unpacked
	_check("bag unpacked at home", _col().bag.is_empty() and _col().bag_eggs.is_empty() and home_after >= home_before + bag_items - 0, "%d items, %d eggs" % [bag_items, bag_eggs])
	_check("found eggs rest on the shelf", _col().eggs.size() == shelf_before + bag_eggs)
	_check("no destination left loaded", main.get_children().filter(func(n: Node) -> bool: return n is DestinationWorld and not n.is_queued_for_deletion()).is_empty())


func _shelf_and_hatch() -> void:
	var life: LifeCycle = main.life
	var props: ExpeditionProps = main.props
	# wave the grown creature off the quick way, then wake a bred egg
	_check("shelf refuses while a creature is in care", props.choose_block_reason() != "")
	life.dev_new_egg()
	await _until(func() -> bool: return life.phase == "egg" and life.egg != null and props.choose_block_reason() == "", 20.0)
	var idx := -1
	for i in _col().eggs.size():
		if Species.is_hybrid(str(_col().eggs[i].get("species", ""))):
			idx = i
	if idx < 0:
		_expo().dev_spawn_egg("wildbloom", "mossfluff")
		idx = _col().eggs.size() - 1
	var rec: Dictionary = _col().eggs[idx]
	var total := _col().eggs.size() + 1
	props.choose_egg(idx, _pl())
	await _wait(1.0)
	_check("chosen egg is now the active egg", life.egg != null and life.egg.special == str(rec.get("egg", "")))
	_check("no egg lost or duplicated by the swap", _col().eggs.size() + 1 == total, "%d on shelf" % _col().eggs.size())
	life.dev_complete_incubation()
	await _until(func() -> bool: return life.phase == "creature" and life.creature != null, 40.0)
	var c := life.creature
	_check("hybrid hatched from the family egg", c != null and c.species_id == str(rec.get("species", "")), c.species_id if c else "none")
	_check("inherited genes reached the creature", c != null and not c.genes.is_empty())
	_check("scrapbook knows the hatched breed", str(_col().species_seen.get(c.species_id if c else "", "")) == "hatched")
	if c:
		await _wait(2.0)
		await _view(c.global_position - Vector3(0, 0.3, 0), 4.6, 60.0, 22.0)
		await _shot("hybrid_hatched_%s.png" % c.species_id)
		_follow_player()


func _egg_gallery() -> void:
	var life: LifeCycle = main.life
	var props: ExpeditionProps = main.props
	life.dev_new_egg()
	await _until(func() -> bool: return life.phase == "egg" and life.egg != null and props.choose_block_reason() == "", 20.0)
	for k: String in SpecialEggs.IDS:
		_expo().dev_spawn_egg(k)
		var total := _col().eggs.size() + 1
		props.choose_egg(_col().eggs.size() - 1, _pl())
		await _wait(1.2)
		_check("%s egg woken from the shelf" % k, life.egg != null and life.egg.special == k and _col().eggs.size() + 1 == total)
		if shots_dir != "" and life.egg:
			# staged on the open plaza for the picture (the wake-up spot is by the fence)
			life.egg.global_position = Vector3(1.0, DioramaLayout.height_at(1.0, 1.2) + Egg.RADIUS + 0.02, 1.2)
			life.egg.linear_velocity = Vector3.ZERO
			life.egg.angular_velocity = Vector3.ZERO
			await _wait(0.5)
			await _view(life.egg.global_position - Vector3(0, 0.35, 0), 5.8, 0.0, 16.0)
			await _wait(0.8)
			await _shot("egg_%s.png" % k)
	_follow_player()
	await _breeds_lineup()


## Every breed side by side for the screenshot set (a staging lineup, not gameplay).
func _breeds_lineup() -> void:
	if shots_dir == "":
		return
	var root := Node3D.new()
	main.add_child(root)
	var ids: Array = Species.all_ids()
	var base := Vector3(1.0, 0, 0.6)  # the plaza
	for i in ids.size():
		var m := CreatureModel.new()
		root.add_child(m)
		m.build(str(ids[i]), 11 + i, {"tint": 0.0, "pattern": "spots" if i == 3 else "", "glow": 0.0})
		m.size = 1.0
		m.pose = "happy"
		m.mood = 0.9
		m.position = base + Vector3((i - 2.5) * 1.6, 0.0, 0.0)
		m.position.y = DioramaLayout.height_at(m.position.x, m.position.z)
		m.rotation.y = deg_to_rad(10.0)
	GraphicsProfile.apply_subtree(root)
	var egg: Node3D = main.life.egg
	if egg:
		egg.visible = false
	await _view(base + Vector3(0, 0.6, 0), 9.0, 0.0, 14.0)
	await _wait(1.0)
	await _shot("breeds_lineup.png")
	if egg and is_instance_valid(egg):
		egg.visible = true
	root.queue_free()
	_follow_player()


func _panels() -> void:
	var sb: Scrapbook = main.scrapbook
	sb.open()
	await _wait(0.4)
	for sec: String in Scrapbook.SECTIONS:
		sb.show_section(sec)
		await _wait(0.5)
		await _shot("scrapbook_%s.png" % sec)
	_check("scrapbook shows the hollow as visited", int(_col().visited.get("hollow", 0)) >= 1)
	sb.close()
	main.open_map()
	await _wait(0.5)
	await _shot("world_map.png")
	main.world_map.visible = false
	main.bag_panel.toggle()
	await _wait(0.4)
	await _shot("bag_errands.png")
	main.bag_panel.toggle()
	main.open_shelf()
	await _wait(0.4)
	await _shot("egg_shelf_panel.png")
	main.storage_panel.visible = false


func _finish() -> void:
	var failed := 0
	for ch in _checks:
		if not ch[1]:
			failed += 1
	print("[expobot] %d checks, %d failed (wall %.0f s)" % [_checks.size(), failed, (Time.get_ticks_msec() - _t0) / 1000.0])
	get_tree().quit(0 if failed == 0 else 1)
