class_name Expedition
extends Node
## Milestone 004: balloon trips to handcrafted destinations.
##
## Owns the shared Collection (bag, finds, eggs, quests, notes) and the one
## destination that is loaded while the gardeners are away. Travelling
## pauses the homestead completely: its nodes are hidden and their
## processing (and physics) disabled, so nothing is simulated or punished
## while nobody is there; it all resumes exactly as it was.
##
## The host decides a trip "plan" (which spots, which animals, a reunion,
## the travelling companion) and shares it; every machine builds the same
## destination from it, so ids ("x<visit>s3", "x<visit>w1" ...) match. The
## guest only mirrors; every action goes through the host.

signal changed

static var away := false

const L := preload("res://src/world/layout.gd")
const RANDOM_SPOTS := 5
const REUNION_CHANCE := 0.22
const TRADE_PRICE := [8, 14, 26]

var main: Node
var collection := Collection.new()
var dest := ""
var visit := 0
var trip_seed := 0
var plan := {}
var world: DestinationWorld
var npcs := {}
var spots: Array = []
var wilds: Array = []
var companion: Companion
var found := {}
var bred := false
var traded := false
var curtain: TravelCurtain
var home_landing := Vector3.INF
## Dev/playtest overrides (DevTools): force a reunion, choose a hybrid.
var force_reunion := false
var _weather_hidden := false
var force_child := ""
var _look := {}
var _hidden: Array = []
var _cam_saved := {}
var _hud_saved := {}
var _amb: AudioStreamPlayer
var _one: AudioStreamPlayer
var _amb_t := 8.0
var _busy := false
var _rng := RandomNumberGenerator.new()
var _return_armed := 0.0


func setup(m: Node) -> void:
	main = m
	name = "Expedition"
	_rng.randomize()
	curtain = TravelCurtain.new()
	m.add_child(curtain)
	curtain.build()
	_amb = AudioStreamPlayer.new()
	_amb.volume_db = -10.0
	add_child(_amb)
	_one = AudioStreamPlayer.new()
	_one.volume_db = -14.0
	add_child(_one)
	NetSync.reg(self, "expo")


func is_away() -> bool:
	return dest != ""


# --- leaving ----------------------------------------------------------------------------------
func travel_block_reason() -> String:
	if dest != "":
		return "You're already out exploring."
	if _busy:
		return "The balloon is getting ready..."
	var ph: String = main.life.phase
	if ph in ["hatching", "farewell", "summary"]:
		return "Not just now: something important is happening at home."
	return ""


## The homestead creature, if it is grown enough to come along.
func companion_info() -> Dictionary:
	var c: Creature = main.life.creature
	if c == null or not is_instance_valid(c) or main.life.phase != "creature" or c.stage() < 2:
		return {}
	return {
		"sp": c.species_id, "nm": c.creature_name, "sd": c.creature_seed, "h": c.height(), "tr": c.mind.trait_name, "genes": c.genes.duplicate(true),
		"parent": {"name": c.creature_name, "species": c.species_id, "stage": c.stage(), "trait": c.mind.trait_name,
			"happy": c.needs.happy, "trust": c.needs.trust, "warmth": c.mind.facet("warmth"), "genes": c.genes.duplicate(true), "favourite": c.favourite},
	}


func bring_reason() -> String:
	var c: Creature = main.life.creature
	if c == null or not is_instance_valid(c) or main.life.phase != "creature":
		return "(No creature to bring along right now)"
	if c.stage() < 2:
		return "(%s is too young to travel; adults can come along)" % c.creature_name
	return ""


func begin_travel(d: String, bring: bool) -> void:
	if Net.is_client():
		NetSync.request("travel", [d, bring])
		return
	var why := travel_block_reason()
	if why == "" and not collection.is_unlocked(d):
		why = "That place is still a mystery."
	if why != "":
		main.notify(why, 3.0)
		return
	_busy = true
	for p: Player in main.players:
		if not p.held.is_empty():
			main.drop_for(p)
	net_curtain("Off to %s..." % Destinations.display_name(d))
	await get_tree().create_timer(0.9).timeout
	var comp := companion_info() if bring else {}
	_arrive(d, _rng.randi(), visit + 1, {"comp": comp})
	_busy = false


func net_curtain(text: String) -> void:
	curtain.show_text(text)
	NetSync.fx(self, "net_curtain", [text])


# --- arriving -----------------------------------------------------------------------------------
func _arrive(d: String, seed_v: int, v: int, p: Dictionary) -> void:
	if world:
		_teardown()
	visit = v
	dest = d
	trip_seed = seed_v
	plan = p
	found = {}
	bred = false
	traded = false
	away = true
	_hide_home()
	if _look.is_empty():
		_look = DestLook.snapshot(main.atmosphere)
	DestLook.apply(main.atmosphere, d)
	world = DestinationWorld.new()
	main.add_child(world)
	world.build(d, main.fader, main.resolver)
	DestTerrain.current = world.terrain
	if not Net.is_client() and not plan.has("spots"):
		_make_plan()
	_populate()
	GraphicsProfile.apply_subtree(world)
	_place_players(world.landing, 0.0)
	_setup_camera()
	_start_ambience()
	curtain.lift()
	if not Net.is_client():
		var first := int(collection.visited.get(d, 0)) == 0
		collection.visited[d] = int(collection.visited.get(d, 0)) + 1
		if first:
			collection.note("place", "First visit to %s." % Destinations.display_name(d))
		var saved := Net.actor
		Net.actor = null
		main.notify("Welcome to %s! %s" % [Destinations.display_name(d), "Look for glinting spots, say hello to the locals." if first else "Things have moved about since last time."], 5.0)
		if companion:
			main.notify("%s hops out of the basket, eager to explore." % companion.creature_name(), 3.5)
		Net.actor = saved
		main.hud.hint("Explore together: E searches, talks and greets · B bag & errands · G (twice) flies home", 7.0)
		main._mark_dirty()
	_refresh_status()
	changed.emit()


## Host: what this trip holds. Handcrafted spots stay until found; random
## spots, animals and the odd reunion change every visit.
func _make_plan() -> void:
	var info := Destinations.info(dest)
	var r := RandomNumberGenerator.new()
	r.seed = trip_seed
	var sp := []
	var randoms := []
	for i in world.spots.size():
		var s: Dictionary = world.spots[i]
		if str(s["sid"]) != "":
			if not collection.spots_found.has(str(s["sid"])):
				sp.append([i, ""])
		else:
			randoms.append(i)
	# shuffle deterministically
	for i in range(randoms.size() - 1, 0, -1):
		var j := r.randi() % (i + 1)
		var t: int = randoms[i]
		randoms[i] = randoms[j]
		randoms[j] = t
	var n := mini(RANDOM_SPOTS, randoms.size())
	for i in n:
		sp.append([randoms[i], ""])
	var egg_chance := float(info.get("egg_chance", 0.3)) + (0.35 if int(collection.visited.get(dest, 0)) == 0 else 0.0)
	if randoms.size() > n and r.randf() < egg_chance:
		var kinds: Array = info.get("eggs", ["sunstone"])
		sp.append([randoms[n], kinds[r.randi() % kinds.size()]])
	var wl := []
	var wild_sp: Array = info.get("wild", [])
	var at: Array = world.wild_spots.duplicate()
	var traits := ["playful", "lazy", "mischievous", "timid"]
	var count := mini(at.size(), 2 + r.randi() % 2)
	for i in count:
		var spc: String = wild_sp[i % wild_sp.size()] if not wild_sp.is_empty() else "fluffle"
		wl.append({"sp": spc, "crit": false, "tr": traits[r.randi() % 4], "sd": r.randi() % 100000, "at": at[i], "g": {"tint": r.randf_range(-0.05, 0.05), "warmth": r.randf()}, "ru": {}})
	for i in range(count, mini(at.size(), count + 2)):
		wl.append({"sp": str(info.get("critter", "bristlepuff")), "crit": true, "tr": "", "sd": r.randi() % 100000, "at": at[i], "g": {}, "ru": {}})
	var rec := _pick_reunion(r)
	if not rec.is_empty():
		var spot: Vector3 = at[r.randi() % at.size()] if not at.is_empty() else world.landing + Vector3(3, 0, -3)
		wl.append({"sp": str(rec.get("species", "fluffle")), "crit": false, "tr": str(rec.get("trait", "")), "sd": int(rec.get("seed", 1)), "at": spot + Vector3(1.2, 0, 0.8), "g": rec.get("genes", {}), "ru": rec})
	var trade_pool := ["sunroot_seeds", "moonbean_seeds", "glowberry_seeds", "puffcap_spores", "spice_bundle", "bunting", "feather_wand", "wicker_bird"]
	plan["spots"] = sp
	plan["wild"] = wl
	plan["trade"] = trade_pool[r.randi() % trade_pool.size()]
	force_reunion = false


func _pick_reunion(r: RandomNumberGenerator) -> Dictionary:
	var released: Array = main.scrapbook.entries if main.scrapbook else []
	if released.is_empty() or (not force_reunion and r.randf() >= REUNION_CHANCE):
		return {}
	var fitting := []
	for e: Dictionary in released:
		var places: Array = Destinations.info(dest).get("wild", [])
		if str(e.get("species", "")) in places or Species.is_hybrid(str(e.get("species", ""))) or force_reunion:
			fitting.append(e)
	if fitting.is_empty():
		return {}
	return (fitting[r.randi() % fitting.size()] as Dictionary).duplicate(true)


func _populate() -> void:
	var res: AssetResolver = main.resolver
	var info := Destinations.info(dest)
	for id: String in info.get("npcs", []):
		var n := Npc.new()
		n.set_meta("net_dynamic", true)
		n.setup(id, res)
		var at: Dictionary = world.npc_spots.get(id, {"pos": world.landing + Vector3(2, 0, -2), "yaw": 0.0})
		var pos: Vector3 = at["pos"]
		n.position = world.ground(pos.x, pos.z)
		n.model.rotation.y = float(at.get("yaw", 0.0))
		world.add_child(n)
		n.refresh(collection)
		Interactable.attach(n, Vector3.ZERO, 1.8, _npc_action.bind(n), _npc_use.bind(n), 2.05)
		NetSync.reg(n, "x%dn%s" % [visit, id])
		npcs[id] = n
	var sp: Array = plan.get("spots", [])
	for i in sp.size():
		var e: Array = sp[i]
		var src: Dictionary = world.spots[int(e[0])]
		var s := DiscoverySpot.new()
		s.position = src["pos"]
		s.sid = str(src["sid"])
		s.item = str(src["item"])
		world.add_child(s)
		s.build(str(src["hide"]) if str(e[1]) == "" else "nest", str(e[1]), res, world.low)
		s.searched.connect(_on_search)
		NetSync.reg(s, "x%ds%d" % [visit, i])
		spots.append(s)
	var wl: Array = plan.get("wild", [])
	for i in wl.size():
		var w: Dictionary = wl[i]
		var wc := WildCreature.new()
		wc.expo = self
		wc.setup(str(w["sp"]), bool(w["crit"]), str(w["tr"]), int(w["sd"]), w.get("g", {}), res, w.get("ru", {}))
		var at: Vector3 = w["at"]
		var safe := world.terrain.safe_spot(Vector3(at.x, 0, at.z))
		wc.position = world.ground(safe.x, safe.z)
		var key := "%s:%s" % [dest, w["sp"]]
		wc.trust = maxf(wc.trust, clampf(0.15 + float(collection.befriended.get(key, 0.0)), 0.0, 0.7))
		world.add_child(wc)
		NetSync.reg(wc, "x%dw%d" % [visit, i], true)
		if Net.is_client():
			NetSync.instance.make_puppet(wc)
		else:
			collection.see_species(str(w["sp"]))
		wilds.append(wc)
	var comp: Dictionary = plan.get("comp", {})
	if not comp.is_empty():
		companion = Companion.new()
		companion.setup(comp, res)
		var cp := world.landing + Vector3(1.6, 0, 1.2)
		companion.position = world.ground(cp.x, cp.z)
		world.add_child(companion)
		NetSync.reg(companion, "x%dc" % visit, true)
		if Net.is_client():
			NetSync.instance.make_puppet(companion)
	if world.balloon:
		world.balloon.set_meta("net_dynamic", true)
		NetSync.reg(world.balloon, "x%db" % visit)
		Interactable.attach(world.balloon, Vector3(0.0, 0.0, 0.9), 1.9, _balloon_action, _balloon_use, 1.9)
	for k: String in found:
		var idx := int(k)
		if idx >= 0 and idx < spots.size():
			(spots[idx] as DiscoverySpot).found = true


func _balloon_action(_p: Node) -> String:
	return "Fly home with everything you found"


func _balloon_use(_p: Node) -> void:
	begin_return()


func _place_players(at: Vector3, spread: float) -> void:
	var terr := DestTerrain.current
	for p: Player in main.players:
		p.egg = null
		if p.puppet:
			continue
		var off := Vector3(1.3, 0, 1.4) if p.player_id == 1 else Vector3(-0.9, 0, 1.6)
		var pos := at + off * (1.0 + spread)
		var y := terr.height_at(pos.x, pos.z) if terr else L.height_at(pos.x, pos.z)
		p.global_position = Vector3(pos.x, y + 0.08, pos.z)
		p.velocity = Vector3.ZERO


func _setup_camera() -> void:
	var cam: OrbitCamera = main.cam
	if _cam_saved.is_empty():
		_cam_saved = {"bounds": cam.bounds, "overview": cam.overview, "secondary": cam.secondary}
	cam.bounds = Vector2(world.terrain.a - 2.5, world.terrain.b - 2.5)
	cam.overview = Vector3(0, 0, 0.5)
	cam.secondary = companion
	cam.follow = main.player
	main.fader.focus_nodes.assign(main.players + ([companion] if companion else []))
	if _hud_saved.is_empty():
		_hud_saved = {"egg": main.hud.egg, "creature": main.hud.creature}
	main.hud.egg = null
	main.hud.creature = null


# --- the homestead pauses ----------------------------------------------------------------
func _home_nodes() -> Array:
	var out := [main.diorama, main.homestead, main.weather, main.sound, main.life]
	if main.life.egg and is_instance_valid(main.life.egg):
		out.append(main.life.egg)
	if main.life.creature and is_instance_valid(main.life.creature):
		out.append(main.life.creature)
	if main.get("props") and main.props:
		out.append(main.props)
	return out


func _hide_home() -> void:
	if not _hidden.is_empty():
		return
	for n: Node in _home_nodes():
		if n == null:
			continue
		_hidden.append([n, n.process_mode, (n as Node3D).visible if n is Node3D else true])
		n.process_mode = Node.PROCESS_MODE_DISABLED
		if n is Node3D:
			(n as Node3D).visible = false


func _show_home() -> void:
	for e: Array in _hidden:
		var n: Node = e[0]
		if not is_instance_valid(n):
			continue
		n.process_mode = e[1]
		if n is Node3D:
			(n as Node3D).visible = e[2]
	_hidden.clear()


# --- coming home ----------------------------------------------------------------------------
func request_return(by: Node) -> void:
	if dest == "":
		return
	if _return_armed > 0.0:
		begin_return()
		return
	_return_armed = 4.0
	if by == main.player:
		main.hud.toast("Press G again to fly home. Everything in the bag comes along.", 3.5)


func begin_return() -> void:
	if Net.is_client():
		NetSync.request("return")
		return
	if dest == "" or _busy:
		return
	_busy = true
	net_curtain("Flying home...")
	await get_tree().create_timer(0.9).timeout
	var where := dest
	var u := collection.unpack()
	var c: Creature = main.life.creature
	if companion and c and is_instance_valid(c):
		c.needs.add("happy", 0.15)
		c.needs.add("trust", 0.05)
	_go_home()
	var saved := Net.actor
	Net.actor = null
	var items: Dictionary = u["items"]
	var n := 0
	for id: String in items:
		n += int(items[id])
	var text := "Home again from %s." % Destinations.display_name(where)
	if n > 0:
		text += " Unpacked %d find%s." % [n, "" if n == 1 else "s"]
	if int(u["eggs"]) > 0:
		text += " %d egg%s now rest%s on the egg shelf by the cottage." % [int(u["eggs"]), "" if int(u["eggs"]) == 1 else "s", "s" if int(u["eggs"]) == 1 else ""]
	if c and companion:
		text += " %s had a wonderful time." % c.creature_name
	main.notify(text, 6.0)
	Net.actor = saved
	_busy = false
	main.save_world()


func _go_home() -> void:
	_teardown()
	dest = ""
	plan = {}
	away = false
	_show_home()
	DestLook.restore(main.atmosphere, _look)
	_look = {}
	var cam: OrbitCamera = main.cam
	if not _cam_saved.is_empty():
		cam.bounds = _cam_saved["bounds"]
		cam.overview = _cam_saved["overview"]
		_cam_saved = {}
	cam.follow = main.player
	var life: LifeCycle = main.life
	cam.secondary = life.creature if life.creature else life.egg
	main.fader.focus_nodes.assign(main.players + ([life.creature] if life.creature else ([life.egg] if life.egg else [])))
	main.hud.egg = life.egg
	main.hud.creature = life.creature
	_hud_saved = {}
	for p: Player in main.players:
		p.egg = life.egg
	var land := home_landing if home_landing != Vector3.INF else L.PLAYER_START
	for p: Player in main.players:
		if p.puppet:
			continue
		var off := Vector3(1.2, 0, 1.4) if p.player_id == 1 else Vector3(-0.8, 0, 1.6)
		var pos := FallRecovery.safe_spot(land + off, [])
		p.global_position = pos + Vector3(0, 0.08, 0)
		p.velocity = Vector3.ZERO
	curtain.lift()
	_refresh_status()
	changed.emit()


func _teardown() -> void:
	DestTerrain.current = null
	_amb.stop()
	if world and is_instance_valid(world):
		world.queue_free()
	world = null
	npcs.clear()
	spots.clear()
	wilds.clear()
	companion = null
	get_tree().create_timer(0.3).timeout.connect(main.fader.prune)


# --- villagers and errands --------------------------------------------------------------------
func _npc_action(_p: Node, n: Npc) -> String:
	if n.npc_id == "mabel" and _trade_ready():
		var qid := Quests.current_for(collection, "mabel")
		if qid == "" or (Quests.status(collection, qid) == "active" and not Quests.can_complete(collection, qid)):
			return "Talk to Mabel (and see her wares)"
	return "Talk to %s" % n.display_name()


func _npc_use(p: Node, n: Npc) -> void:
	(p as Player).face_towards(n.global_position)
	(p as Player).play_action("wave", 0.6)
	collection.met[n.npc_id] = true
	var qid := Quests.current_for(collection, n.npc_id)
	var q := Quests.info(qid)
	if qid != "" and Quests.status(collection, qid) == "":
		Quests.accept(collection, qid)
		n.say(str(q["offer"]), 9.0)
		_tell_all("New errand from %s: \"%s\" (%s). See the bag (B)." % [n.display_name(), q["title"], Quests.progress_text(collection, qid)], 5.0)
	elif qid != "" and Quests.can_complete(collection, qid):
		var r := Quests.complete(collection, qid)
		n.say(str(q["thanks"]), 9.0)
		_pay(r, str(q["title"]))
		n.refresh(collection)
		net_jingle("quest_complete")
	elif n.npc_id == "mabel" and _trade_ready():
		_trade(p, n)
	elif qid != "":
		n.say(str(q["remind"]), 7.0)
		say_to(p, "%s: %s" % [q["title"], Quests.progress_text(collection, qid)])
	else:
		n.say(n.chatter_line(), 7.0)
	_changed()


func _trade_ready() -> bool:
	return not traded and str(plan.get("trade", "")) != ""


func _trade(p: Node, n: Npc) -> void:
	var id := str(plan["trade"])
	var price: int = TRADE_PRICE[Loot.rarity(id)]
	if main.eco.acorns < price:
		n.say("Ooh, %s today, %d acorns. Come back when your purse is plumper, dearie!" % [Loot.item_name(id).to_lower(), price], 7.0)
		return
	main.eco.spend(price)
	traded = true
	collection.add_bag(id)
	n.say("%s! A fine choice. Into the bag it goes." % Loot.item_name(id), 6.0)
	say_to(p, "Bought %s for %d acorns." % [Loot.describe(id), price])


func _pay(r: Dictionary, title: String) -> void:
	var bits := []
	if int(r.get("acorns", 0)) > 0:
		main.eco.earn(int(r["acorns"]), "quest")
		bits.append("%d acorns" % int(r["acorns"]))
	var items: Dictionary = r.get("items", {})
	for id: String in items:
		bits.append(Loot.describe(id, int(items[id])))
	if str(r.get("egg", "")) != "":
		var rec := SpecialEggs.make(str(r["egg"]), _rng, "quest")
		collection.bag_eggs.append(rec)
		collection.eggs_found[rec["egg"]] = int(collection.eggs_found.get(rec["egg"], 0)) + 1
		bits.append("a %s" % SpecialEggs.display_name(str(r["egg"])))
	var t := "Errand done: \"%s\"! Reward: %s." % [title, ", ".join(bits) if not bits.is_empty() else "warm thanks"]
	if r.has("unlock"):
		t += " New place on the map: %s!" % Destinations.display_name(str(r["unlock"]))
	if r.has("know"):
		var pr := str(r["know"]).split("+")
		t += " Breeding note: %s + %s." % [Species.display_name(pr[0]), Species.display_name(pr[1])]
	if r.has("cart"):
		t += " The egg cart can now order the %s." % SpecialEggs.display_name(str(r["cart"])).to_lower()
	_tell_all(t, 7.0)


# --- discoveries ------------------------------------------------------------------------------
func _on_search(s: DiscoverySpot, by: Node) -> void:
	if s.found or Net.is_client():
		return
	var idx := spots.find(s)
	s.found = true
	found[str(idx)] = true
	(by as Player).face_towards(s.global_position)
	(by as Player).play_action("work", 0.9)
	(by as Player).play_sound("dig", -6.0)
	await get_tree().create_timer(0.7).timeout
	if not is_instance_valid(s) or not is_instance_valid(by):
		return
	var rare := false
	var glow := Color(1.0, 0.92, 0.65)
	var mine := ""
	var other := ""
	if s.egg_kind != "":
		var rec := SpecialEggs.make(s.egg_kind, _rng, dest)
		collection.bag_eggs.append(rec)
		collection.eggs_found[s.egg_kind] = int(collection.eggs_found.get(s.egg_kind, 0)) + 1
		collection.note("egg", "Found a %s in %s." % [SpecialEggs.display_name(s.egg_kind), Destinations.display_name(dest)])
		rare = true
		glow = SpecialEggs.glow_of(rec)
		mine = "A %s, warm and softly glowing! It's tucked safely in the bag." % SpecialEggs.display_name(s.egg_kind)
		other = "Come over here! Your friend found a glowing %s!" % SpecialEggs.display_name(s.egg_kind)
	else:
		var luck := 0.15 * float(Economy.lvl("garden")) / 3.0
		var id := s.item if s.item != "" else Loot.roll(dest, _rng, luck)
		if s.sid != "":
			collection.spots_found[s.sid] = true
		collection.add_bag(id)
		rare = Loot.rarity(id) >= 2
		if Loot.rarity(id) >= 1:
			glow = Loot.info(id).get("color", glow)
		var tag := " (rare find!)" if rare else (" (uncommon)" if Loot.rarity(id) == 1 else "")
		mine = "Found %s in the %s%s. %s" % [Loot.describe(id), s.label(), tag, str(Loot.info(id).get("blurb", ""))]
		other = ("Come over here! Your friend found %s!" if rare else "Your friend found %s.") % Loot.describe(id)
		if rare or s.sid != "":
			collection.note("find", "Found %s in %s." % [Loot.describe(id), Destinations.display_name(dest)])
	s.reveal(rare, glow)
	_tell(by, mine, other, 5.0 if rare else 3.5)
	_changed()


# --- wildlife ---------------------------------------------------------------------------------
func snack_for(_w: WildCreature) -> String:
	var needed := {}
	for qid: String in Quests.active(collection):
		for need: Dictionary in Quests.info(qid).get("needs", []):
			if str(need.get("type", "")) == "bring":
				needed[str(need["item"])] = int(need.get("count", 1))
	var ids := collection.bag.keys()
	ids.sort()
	for id: String in ids:
		if Loot.kind_of(id) == "ingredient" and int(collection.bag[id]) > int(needed.get(id, 0)):
			return id
	return ""


func use_snack(id: String) -> void:
	collection.take(id, 1)
	_changed()


func on_befriended(w: WildCreature) -> void:
	if Net.is_client():
		return
	collection.befriended[dest] = int(collection.befriended.get(dest, 0)) + 1
	var key := "%s:%s" % [dest, w.species]
	collection.befriended[key] = minf(float(collection.befriended.get(key, 0.0)) + 0.1, 0.5)
	var nm := w.display_label().trim_prefix("wild ")
	collection.note("friend", "Made friends with a %s in %s." % [nm, Destinations.display_name(dest)])
	_tell_all("The %s trusts you now! It's a friend." % nm, 4.0)
	_changed()


func introduce_prompt(w: WildCreature) -> String:
	if companion == null or bred or w.bred or w.critter or not w.befriended or companion.busy_t > 0.0:
		return ""
	return "Introduce %s to %s" % [companion.creature_name(), ("the " + w.display_label().trim_prefix("wild ")) if w.wild_name == "" else w.wild_name]


func introduce(w: WildCreature, p: Node, force := false) -> void:
	if Net.is_client() or companion == null:
		return
	var a: Dictionary = (plan.get("comp", {}) as Dictionary).get("parent", {})
	var b := w.as_parent()
	var r := Breeding.evaluate(a, b, dest)
	if force:
		r["ok"] = true
	var side := (companion.global_position - w.global_position)
	side.y = 0.0
	companion.walk_to(w.global_position + side.normalized() * (0.8 + w.height * 0.5), 2.5)
	if not bool(r["ok"]):
		companion.show_emote("note", 2.0)
		var reasons: Array = r["reasons"]
		say_to(p, str(reasons[0]) if not reasons.is_empty() else "They play together for a while, but nothing more comes of it today.")
		return
	bred = true
	w.bred = true
	await get_tree().create_timer(2.6).timeout
	if not is_instance_valid(w) or companion == null:
		bred = false
		return
	companion.celebrate()
	w.celebrate()
	await get_tree().create_timer(2.8).timeout
	if not is_instance_valid(w):
		return
	var rec := Breeding.offspring(a, b, _rng, dest)
	if force_child != "":
		rec["species"] = force_child
		force_child = ""
	collection.bag_eggs.append(rec)
	collection.eggs_found["bred"] = int(collection.eggs_found.get("bred", 0)) + 1
	collection.learn(Breeding.pair_key(str(a.get("species", "")), w.species))
	var mid := (companion.global_position + w.global_position) * 0.5
	net_family_egg(mid, SpecialEggs.glow_of(rec) if SpecialEggs.glow_of(rec).a > 0.0 else Color(1, 0.9, 0.7))
	var nm := str(a.get("name", "Your creature"))
	collection.note("family", "%s and %s became a family in %s. A family egg!" % [nm, w.display_label(), Destinations.display_name(dest)])
	_tell_all("%s and %s played until they were giddy... and left a family egg behind! It's in the bag." % [nm, w.display_label()], 6.0)
	_changed()


func net_family_egg(pos: Vector3, col: Color) -> void:
	_play("breeding_success", -4.0)
	if world:
		var s := DiscoverySpot.new()
		s.position = pos
		world.add_child(s)
		s.build("nest", "", main.resolver, true)
		s.reveal(true, col)
		get_tree().create_timer(6.0).timeout.connect(s.queue_free)
	NetSync.fx(self, "net_family_egg", [pos, col])


func on_reunion(w: WildCreature, _p: Node) -> void:
	if Net.is_client():
		return
	collection.reunions[w.wild_name] = int(collection.reunions.get(w.wild_name, 0)) + 1
	collection.note("reunion", "Met %s again in %s! They remembered us." % [w.wild_name, Destinations.display_name(dest)])
	net_jingle("reunion")
	_tell_all("%s! It's really %s, all grown up and living wild in %s. They remember you!" % [w.wild_name, w.wild_name, Destinations.display_name(dest)], 6.0)
	_changed()


# --- messages and sounds --------------------------------------------------------------------
func say_to(p: Node, text: String) -> void:
	var saved := Net.actor
	Net.actor = p
	main.notify(text, 3.5)
	Net.actor = saved


func _tell_all(text: String, s := 4.0) -> void:
	var saved := Net.actor
	Net.actor = null
	main.notify(text, s)
	Net.actor = saved


## The finder hears the details; the other gardener is told to come and look.
func _tell(by: Node, mine: String, other: String, s := 4.0) -> void:
	say_to(by, mine)
	if Net.is_host() and main.players.size() > 1:
		if by == main.player:
			NetSync.toast_remote(other, s)
		else:
			main.hud.toast(other, s)


func net_jingle(key: String) -> void:
	_play(key, -4.0)
	NetSync.fx(self, "net_jingle", [key])


func _play(key: String, db: float) -> void:
	var s: AudioStream = main.resolver.get_audio(key)
	if s:
		var a := AudioStreamPlayer.new()
		a.stream = s
		a.volume_db = db
		add_child(a)
		a.finished.connect(a.queue_free)
		a.play()


func _start_ambience() -> void:
	var s: AudioStream = main.resolver.get_audio(str(Destinations.info(dest).get("ambience", "")), true)
	if s:
		_amb.stream = s
		_amb.play()
	_amb_t = 6.0


const ONE_SHOTS := {
	"woods": ["amb_bird", "amb_leaves"], "hollow": ["amb_chime", "amb_bloop"],
	"caverns": ["amb_drip", "amb_echo"], "village": ["amb_village_bits", "amb_bird"],
}


func _process(delta: float) -> void:
	_return_armed = maxf(0.0, _return_armed - delta)
	if dest == "":
		return
	_amb_t -= delta
	if _amb_t <= 0.0:
		_amb_t = randf_range(7.0, 15.0)
		var keys: Array = ONE_SHOTS.get(dest, [])
		if not keys.is_empty():
			var s: AudioStream = main.resolver.get_audio(keys[randi() % keys.size()])
			if s:
				_one.stream = s
				_one.pitch_scale = randf_range(0.9, 1.1)
				_one.play()


func _refresh_status() -> void:
	if dest == "":
		main.hud.set_status_line("expo", "")
		if main.weather and _weather_hidden:
			_weather_hidden = false
			main._on_weather_changed(main.weather.model.kind)
		return
	# the homestead's weather stays at home
	main.hud.set_status_line("weather", "")
	_weather_hidden = true
	var n := collection.bag_size()
	main.hud.set_status_line("expo", "🎈 %s  ·  bag: %d  ·  B bag · G G fly home" % [Destinations.display_name(dest), n], Color(0.3, 0.32, 0.2), Color(0.93, 0.97, 0.88, 0.9))


func _changed() -> void:
	_refresh_status()
	changed.emit()
	main._mark_dirty()


# --- network ----------------------------------------------------------------------------------
func net_state() -> Dictionary:
	return {"d": dest, "v": visit, "s": trip_seed, "p": plan, "f": found.keys(), "c": collection.to_dict(), "tr": traded}


func net_apply(d: Dictionary) -> void:
	collection.from_dict(d.get("c", {}))
	traded = bool(d.get("tr", traded))
	var nd := str(d.get("d", ""))
	var nv := int(d.get("v", visit))
	if nd == "" and dest != "":
		_go_home()
	elif nd != "" and (nd != dest or nv != visit):
		for k in d.get("f", []):
			found[str(k)] = true
		_arrive(nd, int(d.get("s", 0)), nv, d.get("p", {}))
	for k in d.get("f", []):
		var ks := str(k)
		found[ks] = true
		var idx := int(ks)
		if idx >= 0 and idx < spots.size():
			(spots[idx] as DiscoverySpot).found = true
	_refresh_status()
	changed.emit()


# --- save ------------------------------------------------------------------------------------
func to_save() -> Dictionary:
	return collection.to_dict()


## A trip interrupted by closing the game ends safely at home: the bag is
## simply unpacked.
func from_save(d: Dictionary) -> void:
	collection.from_dict(d)
	collection.unpack()


# --- playtest / dev ---------------------------------------------------------------------------
func dev_unlock_all() -> void:
	for id: String in Destinations.IDS:
		collection.unlock(id)
	_changed()


## Unlock everything and fly straight to a destination (dev / --dest=).
func dev_travel(d: String, bring := true) -> void:
	dev_unlock_all()
	if dest != "":
		_go_home()
	begin_travel(d, bring and companion_info().size() > 0)


## A special (or bred hybrid) egg appears on the storage shelf at home.
func dev_spawn_egg(kind: String, hybrid := "") -> void:
	var rec := SpecialEggs.make(kind, _rng, "a dev gift")
	if hybrid != "":
		rec["species"] = hybrid
		rec["from"] = "a dev family egg"
	if dest != "":
		collection.bag_eggs.append(rec)
	else:
		collection.eggs.append(rec)
	collection.eggs_found[kind] = int(collection.eggs_found.get(kind, 0)) + 1
	main.notify("%s placed %s." % [SpecialEggs.display_name(kind), "in the bag" if dest != "" else "on the egg shelf"], 3.0)
	_changed()


func dev_cycle_child() -> String:
	var opts := [""] + Species.HYBRID_IDS + Species.IDS
	force_child = opts[(opts.find(force_child) + 1) % opts.size()]
	return force_child


func dev_force_reunion() -> void:
	if main.scrapbook == null or main.scrapbook.entries.is_empty():
		main.notify("No released creatures in the scrapbook yet. Say farewell to one first.", 4.0)
		return
	force_reunion = true
	if dest != "" and not Net.is_client():
		_make_plan()
		dev_refresh_keep_plan()
	else:
		main.notify("The next expedition will bring a reunion.", 3.0)


func dev_refresh_keep_plan() -> void:
	var p := plan.duplicate(true)
	_arrive(dest, trip_seed, visit, p)


func dev_refresh() -> void:
	if dest != "" and not Net.is_client():
		_arrive(dest, _rng.randi(), visit + 1, {"comp": plan.get("comp", {})})


func dev_add_items() -> void:
	for id: String in Loot.ITEMS:
		if Loot.kind_of(id) in ["seed", "ingredient", "toy", "decor", "mineral"]:
			collection.add_home(id, 2)
	_changed()


func dev_complete_quests() -> void:
	for qid: String in Quests.QUESTS:
		if Quests.status(collection, qid) == "":
			Quests.accept(collection, qid)
		if Quests.status(collection, qid) == "active":
			collection.quests[qid] = "done"
			var r: Dictionary = Quests.info(qid).get("reward", {})
			if r.has("unlock"):
				collection.unlock(str(r["unlock"]))
			if r.has("know"):
				collection.learn(str(r["know"]))
			if r.has("cart") and not str(r["cart"]) in collection.cart_special:
				collection.cart_special.append(str(r["cart"]))
	_changed()


func dev_reset_quests() -> void:
	collection.quests.clear()
	collection.spots_found.clear()
	_changed()


func dev_spawn_wild(species: String) -> void:
	if dest == "" or Net.is_client():
		return
	var wc := WildCreature.new()
	wc.expo = self
	wc.setup(species, false, "playful", _rng.randi() % 100000, {"tint": 0.0, "warmth": 0.5}, main.resolver)
	var at: Vector3 = main.player.global_position + main.cam.flat_forward() * 2.5
	wc.position = world.ground(at.x, at.z)
	wc.trust = 0.85
	wc.befriended = true
	world.add_child(wc)
	wilds.append(wc)
	plan["wild"].append({"sp": species, "crit": false, "tr": "playful", "sd": wc.seed_value, "at": wc.position, "g": wc.genes, "ru": {}})
	NetSync.reg(wc, "x%dw%d" % [visit, wilds.size() - 1], true)
	wc._refresh_label()
	_changed()


func dev_trigger_breeding() -> void:
	if companion == null or Net.is_client():
		main.notify("Bring an adult creature along on an expedition first.", 3.0)
		return
	var best: WildCreature = null
	var bd := 1e9
	for w: WildCreature in wilds:
		if w.critter or Breeding.child_species(str(plan["comp"]["sp"]), w.species) == "":
			continue
		var d := w.global_position.distance_to(main.player.global_position)
		if d < bd:
			bd = d
			best = w
	if best == null:
		main.notify("No compatible wild creature here. Try spawning one.", 3.0)
		return
	best.trust = 1.0
	best.befriended = true
	best.bred = false
	bred = false
	introduce(best, main.player, true)
