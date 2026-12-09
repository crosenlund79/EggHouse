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
		if a.begins_with("--shots") or a.begins_with("--autoplay") or a.begins_with("--lifecycle"):
			scripted_run = true
	dev_enabled = dev_enabled or OS.is_debug_build()
	resolver = AssetResolver.new()
	# networking first: shared objects take stable ids while the world is built
	net = NetGame.new()
	add_child(net)
	net.setup(self)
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
	life.setup(self, resolver, diorama, homestead, nav, cam, fader, players)
	life.message.connect(func(t: String, s: float) -> void: notify(t, s))
	life.egg_changed.connect(_on_egg_changed)
	life.creature_changed.connect(_on_creature_changed)
	life.summary_ready.connect(func(r: Dictionary) -> void:
		net_show_summary(r)
		NetSync.fx(self, "net_show_summary", [r]))
	NetSync.reg(self, "main")
	net.sync.close_static()
	if Net.is_client():
		net.sync.puppet_all_static()
	else:
		life.start_egg(false)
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
		dev_panel.build(life)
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
	if Net.pending_message != "":
		hud.toast(Net.pending_message, 6.0)
		Net.pending_message = ""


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
	var v := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	player.intent_move = cam.flat_right() * v.x - cam.flat_forward() * v.y
	cam.key_rotate = Input.get_axis("cam_rotate_right", "cam_rotate_left")
	cam.key_zoom = Input.get_axis("cam_zoom_in", "cam_zoom_out")
	cam.key_tilt = Input.get_axis("cam_tilt_down", "cam_tilt_up")
	if egg:
		_update_station_messages()
	_tips(delta)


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
