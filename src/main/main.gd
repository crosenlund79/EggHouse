extends Node3D
## Entry point: assembles the diorama, care stations, gardener(s), camera,
## interface and audio, runs the life cycle (egg -> creature -> farewell ->
## new egg) and translates local input into intents.
##
## Multiplayer-ready structure: gardeners live in `players`; every station,
## the creature, fall recovery and scoring take the acting gardener as an
## argument. Only this file maps local input to the first gardener.

const L := preload("res://src/world/layout.gd")

var resolver: AssetResolver
var atmosphere: Atmosphere
var weather: Weather
var scrapbook: Scrapbook
var diorama: Diorama
var homestead: Homestead
var nav := NavGrid.new()
var life: LifeCycle
var interaction: InteractionSystem
var egg: Egg
var creature: Creature
var player: Player
var players: Array = []
var cam: OrbitCamera
var hud: Hud
var menu: MainMenu
var summary: SummaryPanel
var dev_panel: DevPanel
var sound: Soundscape
var fader: OcclusionFader
var dev_enabled := false
var net: NetGame
var eco: Economy
var upgrades_panel: UpgradePanel
# Milestone 004: expeditions
var expo: Expedition
var props: ExpeditionProps
var world_map: WorldMap
var bag_panel: BagPanel
var storage_panel: StoragePanel
var bot_run := false
var _autosave_t := 30.0
var _save_soon := -1.0
var _station_seen := {}
var _in_zone := {}
var _tips_t := 20.0
var _tips_seen := {}


func _ready() -> void:
	GameSettings.load_settings()
	GameSettings.check_fell_back()
	if GameSettings.check_launch_guard(get_tree()):
		return
	GameSettings.apply_runtime()
	InputSetup.register()
	var args := OS.get_cmdline_user_args()
	var scripted_run := false
	for a in args:
		if a == "--dev":
			dev_enabled = true
		if a.begins_with("--speed="):
			Balance.time_scale = clampf(float(a.trim_prefix("--speed=")), 0.0, 20.0)
		if a.begins_with("--shots") or a.begins_with("--autoplay") or a.begins_with("--lifecycle") or a.begins_with("--view") or a.begins_with("--expobot"):
			scripted_run = true
		if scripted_run or a.begins_with("--netbot") or a.begins_with("--savetest"):
			bot_run = true
	if bot_run:
		# bots and tours never touch the player's own homestead or scrapbook
		SaveGame.path = SaveGame.SCRIPTED_PATH
		DirAccess.make_dir_recursive_absolute("user://scripted")
		if not "--keep-save" in args:
			SaveGame.erase()
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://scripted/progress.cfg"))
	dev_enabled = dev_enabled or OS.is_debug_build()
	resolver = AssetResolver.new()
	# networking first: shared objects take stable ids while the world is built
	net = NetGame.new()
	add_child(net)
	net.setup(self)
	eco = Economy.new()
	add_child(eco)
	NetSync.reg(eco, "eco")
	expo = Expedition.new()
	add_child(expo)
	expo.setup(self)
	if not Net.is_client() and not Net.cli_join_done:
		for a in args:
			if a.begins_with("--join="):
				Net.cli_join_done = true
				NetGame.reload_as.call_deferred(get_tree(), Net.Mode.CLIENT, a.trim_prefix("--join="))
				return
	atmosphere = Atmosphere.new()
	add_child(atmosphere)
	atmosphere.build()
	fader = OcclusionFader.new()
	add_child(fader)
	diorama = Diorama.new()
	add_child(diorama)
	diorama.build(fader)
	homestead = Homestead.new()
	add_child(homestead)
	homestead.build(resolver, diorama)
	# gardeners: slot 0 is the host's (or the only) gardener, slot 1 a guest's
	var slot := net.local_slot()
	if Net.is_client():
		var host_p := Player.new()
		host_p.setup(resolver, 0)
		host_p.position = Vector3(L.PLAYER_START.x, L.height_at(L.PLAYER_START.x, L.PLAYER_START.z) + 0.05, L.PLAYER_START.z)
		add_child(host_p)
		host_p.make_puppet()
		players.append(host_p)
		NetSync.reg(host_p, "p0")
	player = Player.new()
	player.setup(resolver, slot)
	var start := L.PLAYER_START + (Vector3(1.2, 0, 0.8) if slot == 1 else Vector3.ZERO)
	player.position = Vector3(start.x, L.height_at(start.x, start.z) + 0.05, start.z)
	add_child(player)
	player.model.rotation.y = PI * 0.8
	players.append(player)
	NetSync.reg(player, "p%d" % slot)
	homestead.players = players
	interaction = InteractionSystem.new()
	add_child(interaction)
	interaction.add_player(player)
	cam = OrbitCamera.new()
	add_child(cam)
	cam.follow = player
	cam.focus_changed.connect(atmosphere.set_focus)
	fader.camera = cam.camera
	fader.focus_nodes.assign(players)
	hud = Hud.new()
	add_child(hud)
	hud.build()
	player.item_changed.connect(func(it: Dictionary) -> void:
		hud.set_status_line("held", "" if it.is_empty() else "Holding: " + Items.label(it), Color(0.3, 0.32, 0.25)))
	sound = Soundscape.new()
	add_child(sound)
	sound.build(resolver, L.GREENHOUSE, Vector3(12.1, 0, 3.0), L.COTTAGE, L.NEST)
	diorama.ice_bath.splashed.connect(sound.play_splash)
	homestead.remark.connect(func(t: String) -> void: notify(t, 3.0))
	homestead.bowl.served.connect(func(_by: Node) -> void:
		if creature:
			creature.notice_food_served())
	homestead.dropping_added.connect(func(_potty: bool) -> void: pass)
	player.fell_off.connect(func(_w: String) -> void: pass)
	life = LifeCycle.new()
	add_child(life)
	life.setup(self, resolver, diorama, homestead, nav, cam, fader, players, "user://scripted/progress.cfg" if bot_run else KeeperProgress.PATH)
	life.eco = eco
	life.message.connect(func(t: String, s: float) -> void: notify(t, s))
	life.egg_changed.connect(_on_egg_changed)
	life.creature_changed.connect(_on_creature_changed)
	life.summary_ready.connect(func(r: Dictionary) -> void:
		if not Net.is_client() and r.has("scrap"):
			scrapbook.add_entry(r["scrap"])
			_mark_dirty()
		net_show_summary(r)
		NetSync.fx(self, "net_show_summary", [r]))
	props = ExpeditionProps.new()
	add_child(props)
	props.build(expo, life, resolver, fader)
	homestead.cart.special_kinds = expo.collection.cart_special
	life.hatched.connect(func(sp: String, _kind: String, _genes: Dictionary) -> void:
		expo.collection.see_species(sp, "hatched"))
	weather = Weather.new()
	add_child(weather)
	weather.life = life
	weather.homestead = homestead
	weather.build(atmosphere, resolver)
	weather.changed.connect(_on_weather_changed)
	# scripted runs are reproducible: calm weather unless one is asked for
	var wx := "overcast" if bot_run else ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--weather="):
			wx = a.trim_prefix("--weather=")
	if wx != "":
		weather.set_weather(wx, true)
		weather.snap()
	_on_weather_changed(weather.model.kind)
	_on_speed_changed()
	scrapbook = Scrapbook.new()
	scrapbook.resolver = resolver
	scrapbook.collection = expo.collection
	add_child(scrapbook)
	scrapbook.build(life)
	scrapbook.rename_requested.connect(func(nm: String) -> void:
		if Net.is_client():
			NetSync.request("rename", [nm])
		else:
			rename_creature(nm))
	NetSync.reg(self, "main")
	net.sync.close_static()
	if Net.is_client():
		net.sync.puppet_all_static()
	elif not _load_world():
		life.start_egg(false)
	eco.changed.connect(_on_eco_changed)
	eco.earned.connect(func(n: int, why: String) -> void:
		if why != "care":
			_mark_dirty()
		hud.flash_acorns(n))
	life.phase_changed.connect(func(_p: String) -> void: _mark_dirty())
	_on_eco_changed()
	upgrades_panel = UpgradePanel.new()
	add_child(upgrades_panel)
	upgrades_panel.build(eco)
	upgrades_panel.buy.connect(buy_upgrade)
	homestead.board_requested.connect(func(by: Node) -> void: _open_for(by, "open_board"))
	world_map = WorldMap.new()
	add_child(world_map)
	world_map.build(expo.collection)
	world_map.fly.connect(func(d: String, bring: bool) -> void: expo.begin_travel(d, bring))
	bag_panel = BagPanel.new()
	add_child(bag_panel)
	bag_panel.build(expo.collection)
	storage_panel = StoragePanel.new()
	add_child(storage_panel)
	storage_panel.build(expo.collection)
	storage_panel.block_reason = props.choose_block_reason
	storage_panel.chosen.connect(func(i: int) -> void: props.choose_egg(i, player))
	props.map_requested.connect(func(by: Node) -> void: _open_for(by, "open_map"))
	props.shelf_requested.connect(func(by: Node) -> void: _open_for(by, "open_shelf"))
	expo.changed.connect(func() -> void:
		homestead.cart.special_kinds = expo.collection.cart_special
		if bag_panel.visible:
			bag_panel.refresh()
		if storage_panel.visible:
			storage_panel.refresh())
	homestead.scrapbook_requested.connect(func(by: Node) -> void: _open_for(by, "open_scrapbook"))
	summary = SummaryPanel.new()
	add_child(summary)
	summary.build()
	summary.new_egg_requested.connect(func() -> void:
		if Net.is_client():
			NetSync.request("new_egg")
		else:
			life.request_new_egg())
	if dev_enabled:
		dev_panel = DevPanel.new()
		add_child(dev_panel)
		dev_panel.build(life, self)
	menu = MainMenu.new()
	add_child(menu)
	menu.progress = life.progress
	menu.net = net
	menu.build()
	GraphicsProfile.apply(self, atmosphere, get_viewport())
	if not resolver.overridden.is_empty():
		print("EggHouse: using custom overrides for ", resolver.overridden)
	print("EggHouse: profile ", GameSettings.current_profile(), " (", RenderingServer.get_current_rendering_method(), ")")
	_build_nav.call_deferred()
	var dev := DevTools.maybe_create(self)
	if dev:
		add_child(dev)
	for a in args:
		if a.begins_with("--expobot"):
			var eb := ExpoBot.new()
			eb.main = self
			eb.shots_dir = a.trim_prefix("--expobot").trim_prefix("=")
			add_child(eb)
		if a.begins_with("--lifecycle"):
			var bot := LifecycleBot.new()
			bot.main = self
			bot.shots_dir = a.trim_prefix("--lifecycle").trim_prefix("=")
			add_child(bot)
	net.session.status_changed.connect(hud.set_net_status)
	if Net.is_client():
		net.session.join(Net.join_address)
	for a in args:
		if a == "--host" and not Net.is_client():
			net.start_hosting()
		if a.begins_with("--join") or a == "--host" or a.begins_with("--netbot"):
			scripted_run = true
		if a.begins_with("--savetest"):
			var sb := SaveBot.new()
			sb.main = self
			sb.step = a.trim_prefix("--savetest").trim_prefix("=")
			add_child(sb)
			scripted_run = true
		if a.begins_with("--netbot"):
			var nb := NetBot.new()
			nb.main = self
			nb.role = a.trim_prefix("--netbot").trim_prefix("=")
			add_child(nb)
	if scripted_run or Net.is_client():
		menu.visible = false
		menu.started = true
	else:
		menu.open()
		if GameSettings.fell_back:
			hud.toast("Started in Low graphics because High did not start last time. See Settings.", 6.0)
	for a in args:
		if a.begins_with("--dest=") and not Net.is_client():
			_dev_travel_later.call_deferred(a.trim_prefix("--dest="))
	if Net.pending_message != "":
		hud.toast(Net.pending_message, 6.0)
		Net.pending_message = ""


## Dev / screenshots: `-- --dest=woods` flies straight to a destination.
func _dev_travel_later(d: String) -> void:
	await get_tree().create_timer(1.0).timeout
	expo.dev_travel(d)


func _build_nav() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	nav.build(get_world_3d().direct_space_state)


func _on_egg_changed(e: Egg) -> void:
	egg = e
	hud.egg = e
	if e:
		hud.temperature = e.temperature
		cam.secondary = e
		fader.focus_nodes.assign(players + [e])
		for p: Player in players:
			p.egg = e
		e.life_sign.connect(_on_life_sign)
		e.recalled.connect(func() -> void: notify("The egg is back on the path."))
		GraphicsProfile.apply_subtree(e)
	else:
		hud.temperature = null


func _on_creature_changed(c: Creature) -> void:
	creature = c
	hud.creature = c
	if c:
		cam.secondary = c
		fader.focus_nodes.assign(players + [c])
		c.said.connect(func(t: String) -> void: notify(t, 3.2))
		c.stage_changed.connect(func(st: int) -> void:
			notify("%s grew into a %s!" % [c.creature_name, Creature.STAGES[st].to_lower()], 4.0)
			if st == 3:
				notify("%s is fully grown. When you are ready, ring the bell under the gate arch to say goodbye." % c.creature_name, 10.0, "hint"))
		c.stomped.connect(func(strength: float, pos: Vector3) -> void:
			if pos.distance_to(cam.camera.global_position) < 40.0:
				cam.shake(strength))
		GraphicsProfile.apply_subtree(c)
	else:
		fader.focus_nodes.assign(players)


func _process(delta: float) -> void:
	_save_tick(delta)
	var v := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if (upgrades_panel and upgrades_panel.visible) or (has_node("Scrapbook") and get_node("Scrapbook").visible) or _panel_open():
		v = Vector2.ZERO
	player.intent_move = cam.flat_right() * v.x - cam.flat_forward() * v.y
	cam.key_rotate = Input.get_axis("cam_rotate_right", "cam_rotate_left")
	cam.key_zoom = Input.get_axis("cam_zoom_in", "cam_zoom_out")
	cam.key_tilt = Input.get_axis("cam_tilt_down", "cam_tilt_up")
	if egg and not Expedition.away:
		_update_station_messages()
	if not Expedition.away:
		_tips(delta)


func _panel_open() -> bool:
	return (world_map and world_map.visible) or (bag_panel and bag_panel.visible) or (storage_panel and storage_panel.visible)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		if summary.visible:
			return
		menu.open()
		get_viewport().set_input_as_handled()
		return
	if life.phase in ["hatching", "farewell"]:
		return
	Net.actor = player
	if event.is_action_pressed("interact"):
		if Net.is_client():
			var f := interaction.focus_of(player)
			if f and not player.busy():
				var a := f.get_action(player)
				if a != "" and not a.begins_with("("):
					NetSync.request("interact", [NetSync.id_of(f)])
		else:
			interaction.interact(player)
	elif event.is_action_pressed("drop"):
		_act_or_request("drop", [], func() -> void: drop_for(player))
	elif event.is_action_pressed("listen"):
		_act_or_request("listen", [], func() -> void: pet_or_listen(player))
	elif event.is_action_pressed("cmd_come"):
		_act_or_request("cmd", ["come"], func() -> void: command_for(player, "come"))
	elif event.is_action_pressed("cmd_stay"):
		_act_or_request("cmd", ["stay"], func() -> void: command_for(player, "stay"))
	elif event.is_action_pressed("cmd_bed"):
		_act_or_request("cmd", ["bed"], func() -> void: command_for(player, "bed"))
	elif event.is_action_pressed("recall_egg"):
		var fwd := cam.flat_forward() if player.velocity.length() < 0.1 else player.velocity
		_act_or_request("recall", [fwd], func() -> void: recall_for(player, fwd))
	elif event.is_action_pressed("expo_bag"):
		bag_panel.toggle()
	elif event.is_action_pressed("expo_map"):
		if expo.is_away():
			hud.toast("You're in %s. Press G twice (or use the balloon) to fly home." % Destinations.display_name(expo.dest), 3.0)
		else:
			open_map()
	elif event.is_action_pressed("expo_home"):
		expo.request_return(player)
	elif event.is_action_pressed("toggle_help"):
		hud.toggle_help()
	elif event.is_action_pressed("toggle_ui"):
		hud.toggle_all()
		interaction.prompts_visible = hud.visible
	elif event.is_action_pressed("toggle_fullscreen"):
		GameSettings.fullscreen = DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN
		GameSettings.apply_runtime()
		GameSettings.save_settings()
	elif event.is_action_pressed("dev_panel") and dev_panel:
		dev_panel.toggle()
	elif (event.is_action_pressed("speed_up") or event.is_action_pressed("speed_down")) and dev_enabled:
		var i := Balance.SPEEDS.find(Balance.time_scale)
		i = clampi((i if i >= 0 else 0) + (1 if event.is_action_pressed("speed_up") else -1), 0, Balance.SPEEDS.size() - 1)
		set_speed(Balance.SPEEDS[i])
	Net.actor = null


## Offline/host: do it now. Guest: ask the host to do it for our gardener.
func _act_or_request(kind: String, args: Array, local: Callable) -> void:
	if Net.is_client():
		if not player.busy():
			NetSync.request(kind, args)
	else:
		local.call()


func drop_for(p: Player) -> void:
	var pk := p.drop_item(homestead.items_root())
	if pk and pk.item.get("kind", "") == "ball" and creature:
		creature.notice_throw(pk)


func recall_for(p: Player, fwd: Vector3) -> void:
	if egg and not egg.recovery.is_busy():
		egg.recall_to(p.global_position, fwd)


## A message for the gardener(s) it concerns: the one acting (Net.actor),
## or everyone for world events.
func notify(text: String, seconds := 2.5, kind := "toast") -> void:
	var a := Net.actor
	if a == null or a == player:
		if kind == "hint":
			hud.hint(text, seconds)
		else:
			hud.toast(text, seconds)
	if Net.is_host() and a != player:
		NetSync.toast_remote(text, seconds, kind)


func net_show_summary(r: Dictionary) -> void:
	summary.show_result(r)


## Guest: the host's world has arrived.
func on_net_synced() -> void:
	hud.toast("You're gardening together! The host keeps the homestead saved.", 4.0)


func pet_or_listen(p: Player) -> void:
	if p.busy():
		return
	if creature and not creature.scripted:
		var d := p.global_position.distance_to(creature.global_position)
		if d < creature.radius() + 1.6:
			p.face_towards(creature.global_position)
			p.play_action("pet", 1.0)
			creature.pet(p)
			return
	p.request_listen()


func command_for(p: Player, cmd: String) -> void:
	if creature == null or creature.scripted:
		return
	p.play_action("wave", 0.5)
	p.play_sound("pet", -10.0, 1.4)
	var names := {"come": "Come here, %s!", "stay": "Stay, %s.", "bed": "Off to bed, %s."}
	notify(names[cmd] % creature.creature_name, 1.6)
	creature.command(p, cmd)


func _update_station_messages() -> void:
	var msgs := {"Greenhouse": "Warm, sunny greenhouse air…", "Nest": "Snug in the straw nest.", "Ice bath": "Brrr! Icy water."}
	for z in diorama.zones:
		var inside := z.overlaps_body(egg)
		var was: bool = _in_zone.get(z.display_name, false)
		if inside and not was:
			hud.toast(msgs.get(z.display_name, z.display_name))
			if z.display_name == "Nest":
				sound.play_rustle()
		_in_zone[z.display_name] = inside


## Concise contextual guidance, each tip shown at most a few times.
func _tips(delta: float) -> void:
	_tips_t -= delta
	if _tips_t > 0.0 or (menu and menu.visible):
		return
	_tips_t = 35.0
	var tip := ""
	if egg and life.phase == "egg":
		var why := egg.incubation.limiting_reason(egg.temperature.temperature)
		if why.contains("cold") or why.contains("chilly"):
			tip = "The egg is cold. Roll it into the greenhouse or the nest to warm it."
		elif why.contains("hot") or why.contains("warm"):
			tip = "The egg is too warm. Give it a dip in the ice bath or take it outside."
		elif why == "hungry":
			tip = "The egg is hungry: harvest a vegetable (or cook a meal) and tuck it against the shell (E)."
		elif why == "restless":
			tip = "The egg wants company: settle it in the nest and listen to it (F)."
		else:
			tip = "Keep the egg cosy and fed. Listen (F) for signs of life."
	elif creature and life.phase == "creature":
		var n := creature.needs.most_urgent()
		match n:
			"hunger":
				tip = "%s is hungry. Harvest vegetables, cook at the hearth by the cottage, and fill the bowl." % creature.creature_name
			"thirst":
				tip = "%s is thirsty. Take the bucket to the well, draw water and fill the trough." % creature.creature_name
			"rest":
				tip = "%s is sleepy. Press 3 (Bed); fresh straw from the stack keeps the nest inviting." % creature.creature_name
			"clean":
				tip = "%s is grubby. Brush it (tool rack) or wash it with a bucket of water." % creature.creature_name
			"happy":
				tip = "%s needs some fun: pet it (F) or throw the ball (Q)." % creature.creature_name
			_:
				if creature.mind.manners() < 0.35:
					tip = "Train %s: use 1 Come, 2 Stay, 3 Bed and pet it (F) right after it obeys." % creature.creature_name
				elif homestead.mess_count() > 0:
					tip = "There's a little mess about. The scoop is on the tool rack; the compost is by the potty patch."
	if tip != "" and int(_tips_seen.get(tip, 0)) < 3:
		_tips_seen[tip] = int(_tips_seen.get(tip, 0)) + 1
		hud.hint(tip, 9.0)


func _on_life_sign(kind: String) -> void:
	if egg == null or player.global_position.distance_to(egg.global_position) > 9.0:
		return
	match kind:
		"knock":
			hud.toast("…tok tok…", 1.8)
		"tap":
			hud.toast("tap… tap-tap…", 1.6)
		"murmur":
			hud.toast("A soft hum from inside the shell.", 2.2)
		"coo":
			hud.toast("A tiny coo from inside!", 2.0)
		"heartbeat":
			hud.toast("ba-dum … ba-dum …", 2.2)
		"wobble", "rock":
			hud.toast("The egg wobbles.", 1.6)
		"hop":
			hud.toast("The egg gives a little hop!", 2.0)
		"crack":
			hud.toast("A hairline crack! It won't be long now.", 3.0)


# --- economy, upgrades, saving --------------------------------------------------------
func _on_eco_changed() -> void:
	homestead.props.apply(eco.levels)
	hud.set_status_line("acorns", "%d acorns" % eco.acorns, Color(0.45, 0.3, 0.15))
	apply_world_effects()
	_mark_dirty()


const WEATHER_LINES := {
	"sun": "The sun comes out. The greenhouse warms up nicely.",
	"overcast": "Clouds roll in. A mild, grey spell.",
	"rain": "Rain! It waters the garden beds and tops up the trough.",
	"frost": "A frost settles. Out in the open the egg cools quickly.",
	"fog": "A soft fog drifts across the homestead.",
	"wind": "The wind picks up. Warmth comes and goes faster out in the open.",
}
const WEATHER_ICONS := {"sun": "☀", "overcast": "☁", "rain": "☂", "frost": "❄", "fog": "≋", "wind": "≈"}


func _on_weather_changed(kind: String) -> void:
	apply_world_effects()
	show_weather_pill()
	if Engine.get_process_frames() > 30:
		hud.toast(WEATHER_LINES.get(kind, ""), 3.5)  # each gardener's own screen
	_mark_dirty()


func show_weather_pill() -> void:
	var kind := weather.model.kind
	hud.set_status_line("weather", "%s %s" % [WEATHER_ICONS.get(kind, ""), weather.label()], Color(0.3, 0.36, 0.45), Color(0.93, 0.96, 1.0, 0.8))


## Upgrade (and weather) effects on the care stations' temperatures.
func apply_world_effects() -> void:
	var gh := diorama.greenhouse_zone
	var g := Economy.lvl("greenhouse")
	gh.target_temperature = [38.0, 32.5, 32.5][g]
	gh.rate = [0.045, 0.05, 0.085][g]
	var nest_zone: TemperatureZone = diorama.nest.zone
	nest_zone.insulation_factor = [0.12, 0.08, 0.05][Economy.lvl("bedding")]
	if weather:
		weather.adjust_greenhouse(gh)


## Opens a panel on the screen of the gardener who asked for it.
func _open_for(by: Node, what: String) -> void:
	if by == player:
		call(what)
	elif Net.is_host():
		NetSync.fx(self, what)


func open_board() -> void:
	upgrades_panel.open()


func open_scrapbook() -> void:
	scrapbook.open()


func open_map() -> void:
	world_map.can_bring = expo.bring_reason() == ""
	world_map.bring_why = expo.bring_reason()
	world_map.bring_name = life.creature.creature_name if life.creature and is_instance_valid(life.creature) else ""
	world_map.allow_travel = expo.travel_block_reason() == ""
	world_map.open()


func open_shelf() -> void:
	storage_panel.open()


func buy_upgrade(id: String) -> void:
	if Net.is_client():
		NetSync.request("upgrade", [id])
		return
	var was := Economy.lvl(id)
	var why := eco.buy_upgrade(id)
	if why != "":
		notify(why, 3.0)
		return
	notify("%s upgraded! %s" % [Economy.NAMES[id], Economy.EFFECTS[id][was]], 5.0)
	_upgrade_fanfare(id)
	NetSync.fx(self, "_upgrade_fanfare", [id])


func _upgrade_fanfare(_id: String) -> void:
	var s := resolver.get_audio("upgrade")
	if s:
		var a := AudioStreamPlayer.new()
		a.stream = s
		a.volume_db = -4.0
		add_child(a)
		a.finished.connect(a.queue_free)
		a.play()


func net_request_extra(p: Player, kind: String, args: Array) -> void:
	match kind:
		"upgrade":
			if args.size() > 0:
				buy_upgrade(str(args[0]))
		"new_egg":
			life.request_new_egg()
		"rename":
			if args.size() > 0:
				rename_creature(str(args[0]))
		"travel":
			if args.size() > 1:
				expo.begin_travel(str(args[0]), bool(args[1]))
		"return":
			expo.begin_return()
		"choose_egg":
			if args.size() > 0:
				props.choose_egg(int(args[0]), p)


## Accelerated playtest: simulation speed only (needs, incubation, growth,
## plants, weather, timers). Movement, camera, physics, animation and audio
## stay at normal speed. In LAN play the host decides.
func set_speed(s: float) -> void:
	if Net.is_client():
		hud.toast("The host controls the playtest speed.", 2.5)
		return
	Balance.time_scale = s
	_on_speed_changed()


func _on_speed_changed() -> void:
	var ts := Balance.time_scale
	hud.set_status_line("speed", "" if is_equal_approx(ts, 1.0) else "⏩ Playtest ×%s" % str(snappedf(ts, 0.1)).trim_suffix(".0"), Color(0.55, 0.25, 0.1), Color(1.0, 0.86, 0.62, 0.92))


func net_state() -> Dictionary:
	return {"ts": Balance.time_scale}


func net_apply(d: Dictionary) -> void:
	var ts := float(d.get("ts", 1.0))
	if not is_equal_approx(ts, Balance.time_scale):
		Balance.time_scale = ts
		_on_speed_changed()


func rename_creature(nm: String) -> void:
	var c := life.creature
	if c == null or not is_instance_valid(c) or nm == "" or nm == c.creature_name:
		return
	c.creature_name = nm
	notify("Your creature is now called %s." % nm, 3.0)
	if scrapbook.visible:
		scrapbook.open()
	_mark_dirty()


func _mark_dirty() -> void:
	if _save_soon < 0.0:
		_save_soon = 2.0


func save_world() -> void:
	if Net.is_client() or life == null:
		return
	var data := {
		"eco": eco.to_dict(),
		"life": life.save_state(),
		"home": homestead.save_state(),
	}
	data["weather"] = weather.save_state()
	data["scrapbook"] = scrapbook.to_save()
	data["expo"] = expo.to_save()
	data["props"] = props.save_state()
	SaveGame.write(data)


func _load_world() -> bool:
	if not SaveGame.exists():
		return false
	var d := SaveGame.read()
	if d.is_empty():
		return false
	eco.from_dict(d.get("eco", {}))
	homestead.load_state(d.get("home", {}))
	if d.has("weather"):
		weather.load_state(d["weather"])
	var sb: Array = d.get("scrapbook", [])
	scrapbook.from_save(sb)
	if d.has("expo"):
		expo.from_save(d["expo"])
	if d.has("props"):
		props.load_state(d["props"])
	props.refresh()
	homestead.cart.special_kinds = expo.collection.cart_special
	if not life.load_state(d.get("life", {})):
		return false
	print("EggHouse: homestead restored from ", SaveGame.path)
	return true


func _save_tick(delta: float) -> void:
	if Net.is_client():
		return
	_autosave_t -= delta
	if _save_soon >= 0.0:
		_save_soon -= delta
		if _save_soon < 0.0:
			save_world()
			_autosave_t = 30.0
	if _autosave_t <= 0.0:
		_autosave_t = 30.0
		save_world()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		if life and not Net.is_client() and is_inside_tree():
			save_world()
