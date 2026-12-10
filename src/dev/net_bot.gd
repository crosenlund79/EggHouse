class_name NetBot
extends Node
## Two-instance LAN test (`-- --host --netbot=host` and
## `-- --join=127.0.0.1 --netbot=guest`, then a second guest with
## `--netbot=guest2` to test reconnecting). Each side prints PASS/FAIL
## lines and a summary, then quits (exit code 0 = all passed).
##
## Guest: mirror arrives, takes a tool through the host, drops it,
## double-requests one bucket (must get exactly one), sees the hatchling,
## falls off the edge (shared penalty on the host), then disconnects.
## Host: sees the guest, never holds duplicate items, hatches the egg once
## the guest has tested items, records the guest's fall, keeps the life
## cycle running through the disconnect and welcomes the guest back.

const L := preload("res://src/world/layout.gd")

var main: Node
var role := "host"
var _checks := []
var _t0 := 0


func _ready() -> void:
	_t0 = Time.get_ticks_msec()
	_run.call_deferred()


func _log(msg: String) -> void:
	print("[netbot %s %5.1fs] %s" % [role, (Time.get_ticks_msec() - _t0) / 1000.0, msg])


func _check(name: String, ok: bool, detail := "") -> void:
	_checks.append([name, ok])
	_log(("PASS " if ok else "FAIL ") + name + ("  (" + detail + ")" if detail != "" else ""))


func _wait(sec: float) -> void:
	var t := 0.0
	while t < sec:
		await get_tree().process_frame
		t += get_process_delta_time()


func _wait_for(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return cond.call()


func _finish() -> void:
	var failed := 0
	for c in _checks:
		if not c[1]:
			failed += 1
	_log("SUMMARY %d/%d checks passed" % [_checks.size() - failed, _checks.size()])
	get_tree().quit(1 if failed > 0 else 0)


func _run() -> void:
	match role:
		"host":
			await _host()
		"guest":
			await _guest(true)
		"guest2":
			await _guest(false)
	_finish()


# --- helpers ----------------------------------------------------------------------
func _pickups(kind: String) -> Array:
	var out := []
	for n in main.homestead.items_root().get_children():
		if n is Pickup and not n.is_queued_for_deletion() and n.item.get("kind", "") == kind:
			out.append(n)
	return out


func _count_everywhere(kind: String) -> int:
	var n := _pickups(kind).size()
	for p: Player in main.players:
		if p.held.get("kind", "") == kind:
			n += 1
	return n


func _stand_by(target: Vector3) -> void:
	var p: Player = main.player
	var to := Vector3(target.x + 0.7, 0, target.z + 0.3)
	p.global_position = Vector3(to.x, L.height_at(to.x, to.z) + 0.1, to.z)
	p.velocity = Vector3.ZERO
	p.face_towards(target)
	await _wait(0.3)


# --- host -----------------------------------------------------------------------
func _host() -> void:
	_check("hosting", Net.is_host())
	var joined := await _wait_for(func() -> bool: return main.net.remote_player() != null, 40.0)
	_check("guest gardener appeared", joined)
	if not joined:
		return
	var rp: Player = main.net.remote_player()
	_check("guest gardener wears different colours", rp.model.overalls != main.player.model.overalls)
	# shared purse, weather and playtest speed come from the host
	main.eco.earn(37, "")
	main.weather.set_weather("rain", true)
	main.set_speed(2.0)
	var start := rp.global_position
	var moved := await _wait_for(func() -> bool: return is_instance_valid(rp) and rp.global_position.distance_to(start) > 1.0, 20.0)
	_check("guest movement mirrored on host", moved)
	var got_brush := await _wait_for(func() -> bool: return is_instance_valid(rp) and rp.held.get("kind", "") == "brush", 25.0)
	_check("guest took the brush (host-validated)", got_brush)
	# the bucket must never exist twice, whatever the guest requests
	var max_buckets := 0
	var t := 0.0
	var got_bucket := false
	while t < 15.0:
		max_buckets = maxi(max_buckets, _count_everywhere("bucket"))
		if is_instance_valid(rp) and rp.held.get("kind", "") == "bucket":
			got_bucket = true
		if got_bucket and is_instance_valid(rp) and rp.held.is_empty():
			break
		await get_tree().process_frame
		t += get_process_delta_time()
	_check("guest got the bucket", got_bucket)
	_check("no duplicated bucket", max_buckets == 1, "max %d" % max_buckets)
	# hatch the egg so the guest can see the creature
	main.life.dev_complete_incubation()
	var hatched := await _wait_for(func() -> bool: return main.life.phase == "creature", 20.0)
	_check("egg hatched on host", hatched)
	main.set_speed(1.0)
	var renamed := await _wait_for(func() -> bool: return main.life.creature != null and main.life.creature.creature_name == "Biscuit", 20.0)
	_check("guest renamed the creature (host-validated)", renamed)
	var falls_before: int = main.life.upbringing.falls.size()
	var fell := await _wait_for(func() -> bool: return main.life.upbringing.falls.size() > falls_before, 40.0)
	_check("guest's fall recorded as a shared penalty", fell)
	await _host_expedition(rp)
	var cyc: int = main.life.cycle
	var crea: Creature = main.life.creature
	var left := await _wait_for(func() -> bool: return main.net.remote_player() == null, 40.0)
	_check("guest disconnect handled", left)
	await _wait(1.0)
	_check("life cycle unchanged after disconnect", main.life.cycle == cyc and main.life.creature == crea and main.life.phase == "creature")
	var back := await _wait_for(func() -> bool: return main.net.remote_player() != null, 60.0)
	_check("guest reconnected", back)
	await _wait_for(func() -> bool: return main.net.remote_player() == null, 40.0)


## Milestone 004: the guest starts a trip, both arrive, the guest's find
## lands in the shared bag, the guest flies everyone home.
func _host_expedition(rp: Player) -> void:
	main.life.dev_skip_to_full_growth()
	var expo: Expedition = main.expo
	var went := await _wait_for(func() -> bool: return expo.dest == "woods" and expo.world != null, 40.0)
	_check("guest started a shared expedition", went)
	if not went:
		return
	_check("homestead paused on the host", not main.diorama.visible)
	var bag0 := expo.collection.bag_size()
	var arrived := await _wait_for(func() -> bool: return is_instance_valid(rp) and rp.global_position.distance_to(expo.world.landing) < 8.0, 10.0)
	_check("both gardeners arrived together", arrived)
	var searched := await _wait_for(func() -> bool: return expo.collection.bag_size() > bag0, 30.0)
	_check("guest's discovery went into the shared bag", searched)
	var home := await _wait_for(func() -> bool: return expo.dest == "", 30.0)
	_check("guest flew everyone home", home)
	await _wait(1.0)
	_check("homestead resumed for the host", main.diorama.visible and main.life.creature != null)


func _guest_expedition() -> void:
	var expo: Expedition = main.expo
	await _wait_for(func() -> bool: return main.life.creature != null and main.life.creature.stage() >= 2, 10.0)
	await _wait(1.0)
	expo.begin_travel("woods", true)
	var arrived := await _wait_for(func() -> bool: return expo.dest == "woods" and expo.world != null, 20.0)
	_check("guest arrived in the woods with the host", arrived)
	if not arrived:
		return
	await _wait(1.5)
	_check("discovery spots and villagers mirrored", expo.spots.size() > 0 and expo.npcs.size() > 0, "%d spots, %d villagers" % [expo.spots.size(), expo.npcs.size()])
	_check("wild animals mirrored as puppets", expo.wilds.size() > 0 and expo.wilds.all(func(w: WildCreature) -> bool: return w.puppet))
	_check("our creature came along", expo.companion != null)
	_check("only the destination is loaded", not main.diorama.visible)
	var spot: DiscoverySpot = null
	for sp: DiscoverySpot in expo.spots:
		if not sp.found:
			spot = sp
			break
	if spot:
		var p: Player = main.player
		var at := spot.global_position + Vector3(0.6, 0, 0.3)
		p.global_position = expo.world.ground(at.x, at.z) + Vector3(0, 0.1, 0)
		p.velocity = Vector3.ZERO
		await _wait(0.8)
		var it: Interactable = null
		for ch in spot.get_children():
			if ch is Interactable:
				it = ch
		var bag0 := expo.collection.bag_size()
		NetSync.request("interact", [NetSync.id_of(it)])
		var got := await _wait_for(func() -> bool: return expo.collection.bag_size() > bag0, 6.0)
		_check("our find shows up in the shared bag", got)
		_check("the spot is searched for both of us", spot.found)
	await _wait(1.0)
	expo.begin_return()
	var home := await _wait_for(func() -> bool: return expo.dest == "", 15.0)
	_check("back home together", home and main.diorama.visible)


# --- guest ----------------------------------------------------------------------
func _guest(full: bool) -> void:
	_check("guest mode", Net.is_client())
	var synced := await _wait_for(func() -> bool: return main.net.session.connected() and (main.life.egg != null or main.life.creature != null), 30.0)
	_check("world mirrored from host", synced, "phase %s" % main.life.phase)
	if not synced:
		return
	_check("host gardener visible", main.players.size() == 2 and main.players[0].puppet)
	var plot: GardenPlot = main.homestead.plots[0]
	_check("garden state mirrored", plot.stage != GardenPlot.Stage.EMPTY or plot.growth > 0.0)
	if not full:
		_check("creature present after rejoin", main.life.creature != null and main.life.phase == "creature")
		await _wait(1.5)
		return
	# walk a little so the host sees us move
	main.player.intent_move = Vector3(1, 0, 0)
	await _wait(1.2)
	main.player.intent_move = Vector3.ZERO
	var shared := await _wait_for(func() -> bool: return main.eco.acorns >= Balance.START_ACORNS + 37 and main.weather.model.kind == "rain" and is_equal_approx(Balance.time_scale, 2.0), 6.0)
	_check("shared acorns, weather and speed mirrored", shared, "%d acorns, %s, x%.0f" % [main.eco.acorns, main.weather.model.kind, Balance.time_scale])
	main.set_speed(5.0)
	await _wait(0.3)
	_check("guest cannot change the speed", is_equal_approx(Balance.time_scale, 2.0))
	# take the brush through the host
	var brushes := _pickups("brush")
	_check("brush mirrored", brushes.size() == 1)
	if brushes.size() == 1:
		await _stand_by(brushes[0].global_position)
		NetSync.request("interact", [NetSync.id_of(brushes[0].interactable)])
		var ok := await _wait_for(func() -> bool: return main.player.held.get("kind", "") == "brush", 4.0)
		_check("brush in our hands", ok)
		await _wait(0.6)
		NetSync.request("drop")
		var dropped := await _wait_for(func() -> bool: return main.player.held.is_empty() and _pickups("brush").size() == 1, 4.0)
		_check("dropped brush mirrored back", dropped)
	# ask twice for the same bucket in the same frame
	var buckets := _pickups("bucket")
	if buckets.size() == 1:
		await _stand_by(buckets[0].global_position)
		var bid := NetSync.id_of(buckets[0].interactable)
		NetSync.request("interact", [bid])
		NetSync.request("interact", [bid])
		var ok := await _wait_for(func() -> bool: return main.player.held.get("kind", "") == "bucket", 4.0)
		await _wait(1.0)
		_check("double request gave exactly one bucket", ok and _count_everywhere("bucket") == 1, "count %d" % _count_everywhere("bucket"))
		NetSync.request("drop")
		await _wait(1.0)
	var hatched := await _wait_for(func() -> bool: return main.life.creature != null, 30.0)
	_check("hatchling mirrored", hatched, main.life.creature.creature_name if hatched else "")
	if hatched:
		var c: Creature = main.life.creature
		var p0 := c.global_position
		await _wait(6.0)
		_check("creature has a model and size", c.model != null and c.height() > 0.1, "moved %.1f m" % c.global_position.distance_to(p0))
		NetSync.request("rename", ["Biscuit"])
		var named := await _wait_for(func() -> bool: return c.creature_name == "Biscuit", 6.0)
		_check("rename mirrored back", named)
	# fall off the edge: our own recovery, the host keeps the score
	var p: Player = main.player
	p.global_position = Vector3(L.ISLAND_A + 3.0, -2.0, 0.0)
	var fell := await _wait_for(func() -> bool: return p.recovery.is_busy(), 5.0)
	var back := await _wait_for(func() -> bool: return not p.recovery.is_busy(), 25.0)
	_check("guest fell and parachuted back", fell and back)
	await _guest_expedition()
	await _wait(1.5)
	main.net.session.stop()
	await _wait(0.5)
