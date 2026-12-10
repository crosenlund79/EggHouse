class_name LifeCycle
extends Node
## Acquire egg -> incubate -> hatch -> nurture/train -> grow -> release ->
## another egg. Owns the egg or the creature of the current cycle, the
## upbringing score and the keeper's saved progress, and runs the hatching
## and farewell sequences. Gardeners are passed in, never assumed.

signal phase_changed(phase: String)
signal message(text: String, seconds: float)
signal egg_changed(egg: Egg)
signal creature_changed(creature: Creature)
signal summary_ready(result: Dictionary)
## Milestone 004: species, special egg kind and genes of a new hatchling.
signal hatched(species: String, egg_kind: String, genes: Dictionary)

const L := preload("res://src/world/layout.gd")

var phase := "egg"
var egg: Egg
var creature: Creature
var upbringing := Upbringing.new()
var progress := KeeperProgress.new()
var next_species := ""
var cycle := 0
var resolver: AssetResolver
var diorama: Diorama
var homestead: Homestead
var nav: NavGrid
var cam: OrbitCamera
var fader: OcclusionFader
var players: Array = []
var world: Node3D
var music: AudioStreamPlayer
var _bell_armed := 0.0
var _rng := RandomNumberGenerator.new()
var _growth_rate_sum := 0.0
var _growth_time := 0.0
var _last_result := {}
var _balloon: Balloon
var eco: Economy
var _allowance_t := 0.0


func setup(w: Node3D, res: AssetResolver, dio: Diorama, home: Homestead, grid: NavGrid, camera: OrbitCamera, occl: OcclusionFader, gardeners: Array, progress_path := KeeperProgress.PATH) -> void:
	world = w
	resolver = res
	diorama = dio
	homestead = home
	nav = grid
	cam = camera
	fader = occl
	players = gardeners
	_rng.randomize()
	progress = KeeperProgress.new(progress_path)
	progress.load_progress()
	music = AudioStreamPlayer.new()
	music.volume_db = -6.0
	add_child(music)
	# the farewell bell under the entrance arch
	Interactable.attach(homestead, L.BELL + Vector3(0.6, L.height_at(0.6, L.BELL.z), -0.5), 1.9, _bell_action, _bell_use, 2.3)
	for p in players:
		p.fell_off.connect(_on_fall)
	homestead.cart.buy_requested.connect(buy_egg)
	NetSync.reg(self, "life")


# --- the egg ------------------------------------------------------------------
func start_egg(delivered: bool, at := Vector3.INF, look := {}) -> void:
	cycle += 1
	upbringing = Upbringing.new()
	upbringing.started_msec = Time.get_ticks_msec()
	_growth_rate_sum = 0.0
	_growth_time = 0.0
	_allowance_t = 0.0
	homestead.cart.open_for_sale = false
	egg = Egg.new()
	egg.setup(resolver, mini(progress.rank_index(), Egg.PALETTES.size() - 1) if cycle > 1 else 0, float(look.get("hue", -1.0)), float(look.get("scale", 1.0)))
	if str(look.get("species", "")) != "":
		next_species = str(look["species"])
	egg.species_id = next_species if next_species != "" else Species.random_id(_rng)
	egg.trait_id = str(look.get("trait", ""))
	if str(look.get("special", "")) != "":
		egg.set_special(str(look["special"]), look.get("genes", {}))
	next_species = ""
	var start := L.EGG_START if at == Vector3.INF else at
	egg.position = Vector3(start.x, L.height_at(start.x, start.z) + Egg.RADIUS + 0.05, start.z)
	egg.rotation = Vector3(0, 0.5, PI * 0.5)
	egg.zones = diorama.zones
	egg.ice_bath = diorama.ice_bath
	diorama.ice_bath.egg = egg
	world.add_child(egg)
	NetSync.reg(egg, "egg", true)
	egg.recovery.avoid.assign(players)
	egg.fell_off.connect(_on_fall)
	Interactable.attach(egg, Vector3.ZERO, Egg.RADIUS + 1.1, _egg_action, _egg_use, 1.25)
	for p in players:
		p.egg = egg
	if delivered:
		egg.recovery.deliver(Vector3(L.PLAZA.x + 0.8, 9.0, L.PLAZA.z + 0.6))
		message.emit("A new mysterious egg floats down from the sky!", 4.0)
	_set_phase("egg")
	egg_changed.emit(egg)


func _egg_action(player: Node) -> String:
	if phase != "egg":
		return ""
	var held: Dictionary = player.held
	if Items.is_food(held):
		return "Tuck %s against the shell" % Items.label(held)
	return ""


func _egg_use(player: Node) -> void:
	var held: Dictionary = player.held
	if not Items.is_food(held):
		return
	var amount := Balance.EGG_MEAL_NUTRITION if held.get("kind", "") == "meal" else Balance.EGG_RAW_VEG_NUTRITION
	player.clear_held()
	player.play_action("pet", 1.0)
	egg.feed(amount)
	message.emit("The shell soaks up the goodness. (Nourishment +%d%%)" % int(amount * 100.0), 2.5)


func _process(delta: float) -> void:
	_bell_armed = maxf(0.0, _bell_armed - delta)
	match phase:
		"egg":
			if egg:
				var near := false
				for p in players:
					if p.global_position.distance_to(egg.global_position) < 4.0:
						near = true
				egg.attention = near
				if egg.incubation.is_complete() and not egg.recovery.is_busy():
					_hatch()
		"creature":
			if creature and Net.simulates():
				var sim := Balance.scaled(delta)
				_growth_rate_sum += (0.45 + 0.85 * creature.needs.wellbeing()) / 1.3 * sim
				_growth_time += sim
				# a small allowance while the creature is well looked after
				_allowance_t += sim
				if _allowance_t >= Balance.CARE_ALLOWANCE_SECONDS:
					_allowance_t -= Balance.CARE_ALLOWANCE_SECONDS
					if creature.needs.wellbeing() >= Balance.CARE_ALLOWANCE_WELLBEING and eco:
						eco.earn(Balance.CARE_ALLOWANCE, "care")


func _set_phase(p: String) -> void:
	phase = p
	phase_changed.emit(p)


# --- hatching -----------------------------------------------------------------
func _hatch() -> void:
	_set_phase("hatching")
	upbringing.set_factor("incubation", egg.incubation.average_care())
	if eco:
		var bonus := Balance.HATCH_BONUS + int(round(Balance.HATCH_BONUS * egg.incubation.average_care()))
		eco.earn(bonus, "hatch")
		get_tree().create_timer(9.0).timeout.connect(func() -> void:
			message.emit("The keepers' guild sends %d acorns for a healthy hatching." % bonus, 4.0))
	for p in players:
		p.egg = null
	egg.freeze = true
	cam.follow = egg
	cam.secondary = null
	cam.distance = 7.5
	message.emit("Something is happening… the egg is hatching!", 3.5)
	var tw := create_tween()
	tw.tween_property(egg, "hatch_shake", 1.0, 3.2)
	for i in 5:
		get_tree().create_timer(0.4 + i * 0.6).timeout.connect(func() -> void:
			if egg:
				egg.play_sound("hatch_crack", 0.9 + i * 0.08))
	await get_tree().create_timer(3.6).timeout
	var pos := egg.global_position
	var hue := 0.0
	if egg.shell_material():
		hue = float(egg.shell_material().get_shader_parameter("hue_shift"))
	_burst(pos, hue)
	var sp := _species_for_hatch()
	var egg_trait := egg.trait_id
	var egg_genes: Dictionary = egg.genes.duplicate(true)
	var egg_kind := egg.special
	egg.queue_free()
	egg = null
	egg_changed.emit(null)
	var used := []
	for e in progress.album:
		used.append(e.get("name", ""))
	var nm := Species.random_name(_rng, used)
	creature = Creature.new()
	creature.genes = egg_genes
	world.add_child(creature)
	creature.setup(sp, nm, egg_trait, _rng.randi() % 100000, resolver, nav, homestead)
	creature.global_position = Vector3(pos.x, L.height_at(pos.x, pos.z), pos.z)
	creature.scripted = true
	hatched.emit(sp, egg_kind, egg_genes)
	creature.model.pose = "happy"
	_shell_cap(creature, hue)
	NetSync.reg(creature, "creature", true)
	NetSync.fx(self, "net_hatched", [pos, hue, _creature_info()])
	creature.voice("happy", 2.0)
	creature.show_emote("heart", 3.0)
	cam.follow = creature
	cam.distance = 5.5
	creature_changed.emit(creature)
	var info := Species.info(sp)
	var looks := CreatureLook.describe(egg_genes)
	message.emit("It's a %s%s! Say hello to %s." % [info["name"], (" (" + looks + ")") if looks != "" else "", nm], 5.0)
	await get_tree().create_timer(2.6).timeout
	message.emit("%s seems %s. %s" % [nm, _trait_words(creature.mind.trait_name), info["blurb"]], 6.0)
	await get_tree().create_timer(2.4).timeout
	if creature:
		creature.scripted = false
		creature.state = "idle"
	if players.size() > 0:
		cam.follow = players[0]
	cam.secondary = creature
	cam.distance = 14.0
	_set_phase("creature")
	await get_tree().create_timer(4.0).timeout
	if creature:
		message.emit("Want a different name? Rename %s at the scrapbook by the cottage door." % creature.creature_name, 5.0)


func _species_for_hatch() -> String:
	return egg.species_id if egg and egg.species_id != "" else Species.random_id(_rng)


func _trait_words(t: String) -> String:
	return {"playful": "very playful", "lazy": "wonderfully lazy", "mischievous": "a little mischievous", "timid": "rather timid"}.get(t, t)


func _burst(pos: Vector3, hue: float) -> void:
	var shell_col := Color.from_hsv(fposmod(0.12 + hue, 1.0), 0.18, 0.98)
	for kind in ["shards", "confetti"]:
		var p := GPUParticles3D.new()
		p.one_shot = true
		p.explosiveness = 0.95
		p.amount = 26 if kind == "shards" else 60
		p.lifetime = 2.2 if kind == "shards" else 3.0
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3(0, 1, 0)
		pm.spread = 75.0 if kind == "shards" else 50.0
		pm.initial_velocity_min = 2.5
		pm.initial_velocity_max = 5.5
		pm.gravity = Vector3(0, -9.0 if kind == "shards" else -2.0, 0)
		pm.angular_velocity_min = -360.0
		pm.angular_velocity_max = 360.0
		pm.damping_min = 0.0 if kind == "shards" else 1.5
		pm.damping_max = 0.5 if kind == "shards" else 2.5
		pm.collision_mode = ParticleProcessMaterial.COLLISION_RIGID if kind == "shards" else ParticleProcessMaterial.COLLISION_DISABLED
		if kind == "confetti":
			var g := Gradient.new()
			g.colors = PackedColorArray([Color(0.98, 0.5, 0.55), Color(0.98, 0.85, 0.4), Color(0.5, 0.8, 0.95), Color(0.65, 0.9, 0.55), Color(0.85, 0.65, 0.98)])
			g.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
			var gt := GradientTexture1D.new()
			gt.gradient = g
			pm.color_initial_ramp = gt
		p.process_material = pm
		var mesh: Mesh
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		if kind == "shards":
			var bm := BoxMesh.new()
			bm.size = Vector3(0.16, 0.03, 0.12)
			mat.albedo_color = shell_col
			mesh = bm
		else:
			var qm := QuadMesh.new()
			qm.size = Vector2(0.08, 0.05)
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mesh = qm
		mesh.surface_set_material(0, mat)
		p.draw_pass_1 = mesh
		p.position = pos + Vector3(0, 0.4, 0)
		world.add_child(p)
		p.emitting = true
		get_tree().create_timer(4.0).timeout.connect(p.queue_free)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.85, 0.55)
	light.light_energy = 4.0
	light.omni_range = 5.0
	light.position = pos + Vector3(0, 0.8, 0)
	world.add_child(light)
	var tw := light.create_tween()
	tw.tween_property(light, "light_energy", 0.0, 1.2)
	tw.tween_callback(light.queue_free)
	_play2d("hatch_burst", 0.0, false)
	get_tree().create_timer(0.5).timeout.connect(func() -> void: _play2d("fanfare", -4.0, false))


func _shell_cap(c: Creature, hue: float) -> void:
	var k := MeshKit.new()
	k.jitter = 0.02
	var prof := []
	for i in 7:
		var a := lerpf(0.0, PI * 0.5, float(i) / 6.0)
		prof.append(Vector2(cos(a) * 0.22 + 0.001, sin(a) * 0.2))
	var col := Color.from_hsv(fposmod(0.12 + hue, 1.0), 0.15, 0.98)
	k.add_lathe(Transform3D(), prof, 14, col, Callable(), false, true)
	# zig-zag rim
	for i in 10:
		var a := TAU * i / 10.0
		k.add_tri(Transform3D(), Vector3(cos(a) * 0.22, 0, sin(a) * 0.22), Vector3(cos(a + 0.31) * 0.22, -0.07, sin(a + 0.31) * 0.22), Vector3(cos(a + 0.62) * 0.22, 0, sin(a + 0.62) * 0.22), col)
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(Materials.world())
	mi.name = "ShellCap"
	mi.rotation.z = 0.25
	var top := 0.42 if c.species_id == "fluffle" else (0.22 if c.species_id == "snootle" else 0.4)
	mi.position = Vector3(0, top, 0)
	c.model.head.add_child(mi)
	# the cap falls off after a while
	get_tree().create_timer(45.0).timeout.connect(func() -> void:
		if is_instance_valid(mi):
			mi.queue_free())


func _play2d(sound: String, db: float, echo := true) -> void:
	if echo:
		NetSync.fx(self, "_play2d", [sound, db, false])
	var s := resolver.get_audio(sound) if resolver else null
	if s == null:
		return
	var a := AudioStreamPlayer.new()
	a.stream = s
	a.volume_db = db
	add_child(a)
	a.finished.connect(a.queue_free)
	a.play()


func _on_fall(who: String) -> void:
	if Net.is_client():
		# our own gardener fell on the guest's screen: the host keeps score
		NetSync.request("fell", [who])
		return
	if phase in ["summary"]:
		return
	if Expedition.away:
		message.emit("Whoops! A little parachute ride. (No harm done on expeditions.)", 3.0)
		return
	var penalty := upbringing.record_fall(who)
	var fee := eco.fee(Balance.FALL_FEE_EGG if who == "egg" else Balance.FALL_FEE_PLAYER) if eco else 0
	var text := "Whoops! The egg took a tumble. (-%d upbringing points" if who == "egg" else "Whoaaa! Off the edge… (-%d upbringing points"
	text = text % penalty + (", parachute fee %d acorns)" % fee if fee > 0 else ")")
	message.emit(text, 3.5)


# --- farewell -------------------------------------------------------------------
func can_release() -> bool:
	return phase == "creature" and creature != null and creature.stage() >= 3


func _bell_action(_player: Node) -> String:
	if phase != "creature" or creature == null:
		return ""
	if not can_release():
		return "(the farewell bell: ring it once %s is fully grown)" % creature.creature_name
	if _bell_armed > 0.0:
		return "Ring again to say goodbye to %s" % creature.creature_name
	return "Ring the farewell bell"


func _bell_use(player: Node) -> void:
	if not can_release():
		return
	_ring_bell()
	if _bell_armed > 0.0:
		_bell_armed = 0.0
		start_farewell(player)
	else:
		_bell_armed = 6.0
		message.emit("%s is all grown up. Ring the bell again to call the balloon and say goodbye. (Or wait, and keep caring for it.)" % creature.creature_name, 6.0)


func _ring_bell() -> void:
	NetSync.fx(self, "_ring_bell")
	_play2d("bell", -2.0, false)
	var b := homestead.bell
	var tw := b.create_tween()
	tw.tween_property(b, "rotation:z", 0.45, 0.15)
	tw.tween_property(b, "rotation:z", -0.35, 0.3)
	tw.tween_property(b, "rotation:z", 0.2, 0.3)
	tw.tween_property(b, "rotation:z", 0.0, 0.4)


func start_farewell(by: Node3D) -> void:
	if creature == null or phase != "creature":
		return
	_set_phase("farewell")
	var c := creature
	c.scripted = true
	var f := c.summary()
	upbringing.set_factor("wellbeing", c.needs.average_wellbeing())
	upbringing.set_factor("happiness", c.needs.average_happy())
	upbringing.set_factor("trust", c.needs.trust)
	upbringing.set_factor("manners", c.mind.manners())
	upbringing.set_factor("growth", _growth_rate_sum / _growth_time if _growth_time > 0.0 else 0.6)
	var spot := Vector3(L.PLAZA.x - 0.5, 0, L.PLAZA.z + 0.5)
	var bpos := spot + Vector3(clampf(c.radius() * 1.5 + 1.6, 2.0, 5.0), 0, -0.4)
	bpos.y = L.height_at(bpos.x, bpos.z)
	c.script_walk_to(spot, 1.0)
	message.emit("A balloon is coming for %s…" % c.creature_name, 4.0)
	cam.follow = c
	cam.secondary = null
	cam.distance = clampf(9.0 + c.height() * 2.2, 10.0, 24.0)
	cam.pitch = deg_to_rad(28.0)
	# the gardeners come to the plaza and wave
	for p in players:
		p.frozen = true
	var balloon := Balloon.new()
	world.add_child(balloon)
	balloon.build(c.radius(), c.height(), resolver)
	_balloon = balloon
	NetSync.reg(balloon, "balloon", true)
	balloon.global_position = bpos + Vector3(0, 26.0, 0)
	balloon.burn(2.0)
	var tw := balloon.create_tween()
	tw.tween_property(balloon, "global_position", bpos, 6.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	await tw.finished
	_play2d("fall_land", -8.0)
	await get_tree().create_timer(0.6).timeout
	# the creature climbs aboard
	var wait := 0.0
	while c.is_walking() and wait < 6.0:
		await get_tree().process_frame
		wait += get_process_delta_time()
	c.model.pose = "happy"
	c.voice("happy", -2.0)
	await get_tree().create_timer(1.2).timeout
	c.grounded = false
	var hop := c.create_tween()
	var aboard := balloon.basket_floor()
	var mid := c.global_position.lerp(aboard, 0.5) + Vector3(0, 1.2 + c.height() * 0.3, 0)
	hop.tween_property(c, "global_position", mid, 0.45).set_ease(Tween.EASE_OUT)
	hop.tween_property(c, "global_position", aboard, 0.4).set_ease(Tween.EASE_IN)
	await hop.finished
	c.reparent(balloon)
	_play2d("stomp_shake", -6.0)
	# looks back at the gardener, tears and a whimper
	var watcher: Node3D = by if is_instance_valid(by) else (players[0] if players.size() > 0 else null)
	if watcher:
		var to := watcher.global_position - c.global_position
		c.rotation.y = atan2(to.x, to.z) - balloon.rotation.y
	for p in players:
		p.face_towards(c.global_position)
		p.play_action("wave", 9.0)
	# a close, quiet final look
	var far := cam.distance
	cam.distance = clampf(5.0 + c.height() * 1.6, 6.0, 16.0)
	cam.pitch = deg_to_rad(14.0)
	c.show_emote("heart", 1.6)
	await get_tree().create_timer(1.4).timeout
	c.model.pose = "sad"
	c.set_crying(true)
	await get_tree().create_timer(0.8).timeout
	c.voice("whimper", 0.0)
	message.emit("%s looks back at you one last time." % c.creature_name, 4.5)
	_play_music("farewell_music")
	await get_tree().create_timer(3.2).timeout
	c.voice("whimper", -3.0)
	cam.distance = far
	cam.pitch = deg_to_rad(28.0)
	balloon.burn(2.5)
	var drift := Vector3(-18.0, 0.0, 26.0).rotated(Vector3.UP, _rng.randf_range(-0.5, 0.5))
	var up := balloon.create_tween()
	up.tween_property(balloon, "global_position", balloon.global_position + Vector3(0, 9.0, 0) + drift * 0.15, 5.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	up.tween_property(balloon, "global_position", balloon.global_position + Vector3(0, 22.0, 0) + drift, 12.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	var anchor := Node3D.new()
	world.add_child(anchor)
	cam.follow = anchor
	cam.distance = maxf(cam.distance, 18.0 + balloon.envelope_radius * 1.5)
	cam.pitch = deg_to_rad(16.0)
	var t := 0.0
	while t < 17.0:
		# keep basket and envelope in view while the island stays at the bottom
		var view_mid := balloon.global_position.lerp(balloon.envelope.global_position, 0.45)
		anchor.global_position = L.PLAZA.lerp(view_mid, 0.75)
		if int(t * 10.0) % 40 == 0:
			balloon.burn(1.0)
		await get_tree().process_frame
		t += get_process_delta_time()
	c.set_crying(false)
	message.emit("Goodbye, %s. Safe travels!" % c.creature_name, 4.0)
	await get_tree().create_timer(2.5).timeout
	balloon.queue_free()
	_balloon = null
	anchor.queue_free()
	creature = null
	creature_changed.emit(null)
	for p in players:
		p.frozen = false
	if players.size() > 0:
		cam.follow = players[0]
	cam.distance = 14.0
	cam.pitch = deg_to_rad(42.0)
	_finish(f)


func _finish(f: Dictionary) -> void:
	var total := upbringing.total()
	var gained := total
	var before_rank := progress.rank_name()
	progress.add_points(gained)
	var acorns_gained := int(round(total * Balance.ACORNS_PER_POINT))
	if eco:
		eco.earn(acorns_gained, "release")
	progress.record({"name": f["name"], "species": f["species"], "trait": f["trait"], "score": total, "stars": upbringing.stars(), "cycle": cycle})
	progress.save_progress()
	_last_result = {
		"name": f["name"], "species": f["species"], "species_name": Species.display_name(f["species"]), "trait": f["trait"],
		"total": total, "stars": upbringing.stars(), "breakdown": upbringing.breakdown(), "falls": upbringing.falls.size(),
		"fall_penalty": upbringing.fall_penalty(), "points": progress.points, "gained": gained,
		"rank": progress.rank_name(), "rank_up": progress.rank_name() != before_rank, "next_rank_at": progress.next_rank_at(),
		"album": progress.album.size(), "acorns_gained": acorns_gained, "acorns": eco.acorns if eco else 0,
		"scrap": {
			"name": f["name"], "species": f["species"], "trait": f["trait"], "seed": int(f.get("seed", 0)),
			"height": float(f.get("height", 1.0)), "age": float(f.get("age", 0.0)), "score": total, "stars": upbringing.stars(),
			"quirks": f.get("quirks", []), "favourite": f.get("favourite", ""), "cycle": cycle, "genes": f.get("genes", {}),
			"events": f.get("events", []) + (["Took %d tumble%s off the edge." % [upbringing.falls.size(), "" if upbringing.falls.size() == 1 else "s"]] if upbringing.falls.size() > 0 else []),
			"date": Time.get_date_string_from_system(),
		},
	}
	_set_phase("summary")
	summary_ready.emit(_last_result)


## From the summary panel: the nest is empty; the egg cart has new eggs.
func request_new_egg() -> void:
	if phase != "summary":
		return
	_fade_music()
	homestead.reset_for_new_egg()
	go_empty()


func go_empty() -> void:
	homestead.cart.restock(cycle + 1)
	homestead.cart.open_for_sale = true
	_set_phase("empty")
	var cheapest := homestead.cart.cheapest_slot()
	var can_pay := eco == null or cheapest < 0 or eco.acorns >= int(homestead.cart.offers[cheapest]["price"])
	message.emit("The nest is empty. Fresh mystery eggs wait at the egg cart by the gate%s." % ("" if can_pay else " — the cheapest one can be taken on credit"), 6.0)


## A gardener buys egg `slot` from the cart; it rolls home from there.
func buy_egg(slot: int, by: Node) -> void:
	if phase != "empty" or not Net.simulates():
		return
	var cart := homestead.cart
	if slot < 0 or slot >= cart.offers.size() or cart.offers[slot]["sold"] or not by.held.is_empty():
		return
	var price := cart.price_for(slot, eco.acorns if eco else 0)
	if price > 0 and (eco == null or not eco.spend(price)):
		return
	var o: Dictionary = cart.offers[slot]
	cart.mark_sold(slot)
	by.play_action("wave", 0.6)
	by.play_sound("purchase", -4.0)
	start_egg(false, cart.egg_position(slot), {"hue": o["hue"], "scale": o["scale"], "species": o.get("species", ""), "trait": o.get("trait", ""),
		"special": o.get("special", ""), "genes": o.get("genes", {})})
	message.emit("A mysterious egg! Roll it home to the nest%s." % ("" if price > 0 else " (the egg seller says: pay when it's grown)"), 5.0)


# --- the egg shelf (Milestone 004) ---------------------------------------------------------
## Puts the incubating egg to rest: its record (look, kind and incubation
## state) goes to the shelf and the nest is free. No loss, no copy.
func shelve_egg() -> Dictionary:
	if egg == null or not is_instance_valid(egg):
		return {}
	var es := egg.save_state()
	var rec := {"egg": egg.special, "species": egg.species_id, "genes": egg.genes.duplicate(true), "hue": egg.hue_value,
		"scale": egg.shell_scale, "trait": egg.trait_id, "from": "home", "state": es}
	for p in players:
		p.egg = null
	egg.queue_free()
	egg = null
	egg_changed.emit(null)
	return rec


## Wakes a resting egg from the shelf (or one found on an expedition).
func start_from_record(rec: Dictionary, at: Vector3) -> void:
	var genes: Dictionary = rec.get("genes", {})
	var tr := str(rec.get("trait", ""))
	if tr == "":
		tr = str(genes.get("trait", ""))
	var kind := str(rec.get("egg", ""))
	start_egg(false, at, {"hue": float(rec.get("hue", -1.0)), "scale": float(rec.get("scale", 1.0)), "species": str(rec.get("species", "")),
		"trait": tr, "special": kind, "genes": genes})
	var st: Dictionary = rec.get("state", {})
	if not st.is_empty():
		egg.load_state(st)


## Dev: skip straight to a new egg, whatever is happening.
func dev_new_egg() -> void:
	if phase in ["hatching", "farewell"]:
		return
	if creature:
		creature.queue_free()
		creature = null
		creature_changed.emit(null)
	if egg:
		egg.queue_free()
		egg = null
		egg_changed.emit(null)
	homestead.reset_for_new_egg()
	start_egg(true)


func last_result() -> Dictionary:
	return _last_result


# --- dev helpers ----------------------------------------------------------------
func dev_complete_incubation() -> void:
	if egg and phase == "egg":
		egg.incubation.progress = 1.0


func dev_skip_to_full_growth() -> void:
	if creature:
		creature.set_growth(maxf(creature.growth, Balance.STAGE_FULL + 0.01))


func dev_advance_stage() -> void:
	if creature == null:
		return
	var marks := [Balance.STAGE_JUVENILE, Balance.STAGE_ADULT, Balance.STAGE_FULL, 1.0]
	for m in marks:
		if creature.growth < m - 0.001:
			creature.set_growth(m + 0.001)
			return


func _play_music(key: String) -> void:
	NetSync.fx(self, "_play_music", [key])
	if resolver:
		music.stream = resolver.get_audio(key)
		music.volume_db = -6.0
		music.play()


func _fade_music() -> void:
	NetSync.fx(self, "_fade_music")
	if music.playing:
		var tw := music.create_tween()
		tw.tween_property(music, "volume_db", -40.0, 2.0)
		tw.tween_callback(func() -> void:
			music.stop()
			music.volume_db = -6.0)


## A guest's gardener fell off (their fall plays out on their screen).
func on_remote_fall() -> void:
	_on_fall("player")


# --- network mirror -------------------------------------------------------------
func _creature_info() -> Dictionary:
	if creature == null or not is_instance_valid(creature):
		return {}
	return {"sp": creature.species_id, "nm": creature.creature_name, "tr": creature.mind.trait_name, "sd": creature.creature_seed, "gn": creature.genes}


func net_state() -> Dictionary:
	var d := {"ph": phase, "cy": cycle}
	if egg and is_instance_valid(egg):
		d["egg"] = {"pal": egg.palette_index, "hue": egg.hue_value, "sc": egg.shell_scale, "spc": egg.special, "gn": egg.genes}
	if creature and is_instance_valid(creature):
		d["cr"] = _creature_info()
	if _balloon and is_instance_valid(_balloon):
		d["bl"] = {"r": _balloon.passenger_radius, "h": _balloon.passenger_height}
	return d


func net_apply(d: Dictionary) -> void:
	cycle = int(d.get("cy", cycle))
	var ei: Dictionary = d.get("egg", {})
	if ei.is_empty():
		if egg and is_instance_valid(egg):
			egg.queue_free()
		if egg:
			egg = null
			egg_changed.emit(null)
	elif egg == null or not is_instance_valid(egg) or egg.special != str(ei.get("spc", "")) or egg.hue_value != float(ei.get("hue", egg.hue_value)):
		if egg and is_instance_valid(egg):
			egg.queue_free()
		_mirror_egg(ei)
	var ci: Dictionary = d.get("cr", {})
	if ci.is_empty():
		if creature:
			if is_instance_valid(creature):
				creature.queue_free()
			creature = null
			creature_changed.emit(null)
	else:
		_mirror_creature(ci)
	var bi: Dictionary = d.get("bl", {})
	if bi.is_empty():
		if _balloon and is_instance_valid(_balloon):
			_balloon.queue_free()
		_balloon = null
	elif _balloon == null or not is_instance_valid(_balloon):
		_balloon = Balloon.new()
		world.add_child(_balloon)
		_balloon.build(float(bi.get("r", 0.5)), float(bi.get("h", 1.0)), resolver)
		NetSync.reg(_balloon, "balloon", true)
	var ph := str(d.get("ph", phase))
	if ph != phase:
		_mirror_phase(ph)


func _mirror_egg(ei: Dictionary) -> void:
	egg = Egg.new()
	egg.setup(resolver, int(ei.get("pal", 0)), float(ei.get("hue", -1.0)), float(ei.get("sc", 1.0)))
	egg.set_special(str(ei.get("spc", "")), ei.get("gn", {}))
	egg.zones = diorama.zones
	egg.ice_bath = diorama.ice_bath
	diorama.ice_bath.egg = egg
	world.add_child(egg)
	NetSync.reg(egg, "egg", true)
	NetSync.instance.make_puppet(egg)
	Interactable.attach(egg, Vector3.ZERO, Egg.RADIUS + 1.1, _egg_action, _egg_use, 1.25)
	egg_changed.emit(egg)


func _mirror_creature(ci: Dictionary) -> void:
	if creature and is_instance_valid(creature):
		return
	creature = Creature.new()
	creature.genes = ci.get("gn", {})
	world.add_child(creature)
	creature.setup(str(ci.get("sp", "fluffle")), str(ci.get("nm", "Pip")), str(ci.get("tr", "")), int(ci.get("sd", 0)), resolver, nav, homestead)
	NetSync.reg(creature, "creature", true)
	NetSync.instance.make_puppet(creature)
	creature_changed.emit(creature)


## Guest: the hatching moment, mirrored from the host.
func net_hatched(pos: Vector3, hue: float, ci: Dictionary) -> void:
	_burst(pos, hue)
	if egg and is_instance_valid(egg):
		egg.queue_free()
	egg = null
	egg_changed.emit(null)
	_mirror_creature(ci)
	if creature:
		creature.global_position = Vector3(pos.x, L.height_at(pos.x, pos.z), pos.z)
		_shell_cap(creature, hue)
		cam.follow = creature
		cam.distance = 5.5


## Guest: follow the host's cut-scenes with our own camera.
func _mirror_phase(ph: String) -> void:
	var local: Node3D = players[players.size() - 1] if players.size() > 0 else null
	for p: Player in players:
		if not p.puppet:
			local = p
	match ph:
		"hatching":
			if egg:
				cam.follow = egg
				cam.secondary = null
				cam.distance = 7.5
		"creature", "egg", "summary":
			if local:
				cam.follow = local
			cam.secondary = creature if creature else egg
			cam.distance = 14.0
			cam.pitch = deg_to_rad(42.0)
		"farewell":
			if creature:
				cam.follow = creature
				cam.secondary = null
				cam.distance = clampf(9.0 + creature.height() * 2.2, 10.0, 24.0) + 6.0
				cam.pitch = deg_to_rad(22.0)
	_set_phase(ph)


# --- save -----------------------------------------------------------------------------
func save_state() -> Dictionary:
	var ph := phase
	if ph == "hatching":
		ph = "egg"
	elif ph == "farewell":
		ph = "creature"
	elif ph == "summary":
		ph = "empty"
	var d := {"phase": ph, "cycle": cycle, "next_species": next_species, "upbringing": upbringing.to_dict(), "growth_sum": _growth_rate_sum, "growth_time": _growth_time}
	if egg and is_instance_valid(egg):
		var es := egg.save_state()
		if phase == "hatching":
			es["inc"]["progress"] = 1.0
		d["egg"] = es
	if creature and is_instance_valid(creature) and ph == "creature":
		d["creature"] = creature.save_state()
	return d


## Restores a saved world (offline or host). Returns false if nothing fit.
func load_state(d: Dictionary) -> bool:
	cycle = int(d.get("cycle", 1))
	next_species = str(d.get("next_species", ""))
	var ph := str(d.get("phase", "egg"))
	if ph == "egg" and d.has("egg"):
		var es: Dictionary = d["egg"]
		cycle -= 1  # start_egg counts the cycle again
		next_species = str(es.get("species", next_species))
		start_egg(false, es.get("pos", Vector3.INF), {"hue": es.get("hue", -1.0), "scale": es.get("scale", 1.0), "special": es.get("special", ""), "genes": es.get("genes", {})})
		egg.load_state(es)
	elif ph == "creature" and d.has("creature"):
		var cs: Dictionary = d["creature"]
		creature = Creature.new()
		creature.genes = cs.get("genes", {})
		world.add_child(creature)
		creature.setup(str(cs.get("species", "fluffle")), str(cs.get("name", "Pip")), str(cs.get("trait", "")), int(cs.get("seed", 1)), resolver, nav, homestead)
		var pos: Vector3 = cs.get("pos", L.PLAZA)
		creature.global_position = Vector3(pos.x, L.height_at(pos.x, pos.z), pos.z)
		creature.load_state(cs)
		NetSync.reg(creature, "creature", true)
		creature_changed.emit(creature)
		_set_phase("creature")
	elif ph == "empty":
		cycle = maxi(cycle, 1)
		go_empty()
	else:
		return false
	upbringing.from_dict(d.get("upbringing", {}))
	_growth_rate_sum = float(d.get("growth_sum", 0.0))
	_growth_time = float(d.get("growth_time", 0.0))
	return true
