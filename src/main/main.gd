extends Node3D
## Entry point: assembles the diorama, egg, gardener, camera, interface and
## audio, and translates local input into intents.

const L := preload("res://src/world/layout.gd")

var resolver: AssetResolver
var atmosphere: Atmosphere
var diorama: Diorama
var egg: Egg
var player: Player
var cam: OrbitCamera
var hud: Hud
var sound: Soundscape
var fader: OcclusionFader
var _station_seen := {}
var _in_zone := {}


func _ready() -> void:
	InputSetup.register()
	resolver = AssetResolver.new()
	atmosphere = Atmosphere.new()
	add_child(atmosphere)
	atmosphere.build()
	fader = OcclusionFader.new()
	add_child(fader)
	diorama = Diorama.new()
	add_child(diorama)
	diorama.build(fader)
	# the egg starts lying on its side on the plaza
	egg = Egg.new()
	egg.setup(resolver)
	egg.position = Vector3(L.EGG_START.x, L.height_at(L.EGG_START.x, L.EGG_START.z) + Egg.RADIUS + 0.05, L.EGG_START.z)
	egg.rotation = Vector3(0, 0.5, PI * 0.5)
	egg.zones = diorama.zones
	egg.ice_bath = diorama.ice_bath
	diorama.ice_bath.egg = egg
	add_child(egg)
	player = Player.new()
	player.setup(resolver)
	player.position = Vector3(L.PLAYER_START.x, L.height_at(L.PLAYER_START.x, L.PLAYER_START.z) + 0.05, L.PLAYER_START.z)
	player.egg = egg
	add_child(player)
	player.model.rotation.y = PI * 0.8
	cam = OrbitCamera.new()
	add_child(cam)
	cam.follow = player
	cam.secondary = egg
	cam.focus_changed.connect(atmosphere.set_focus)
	fader.camera = cam.camera
	fader.focus_nodes = [player, egg]
	hud = Hud.new()
	add_child(hud)
	hud.build()
	hud.temperature = egg.temperature
	sound = Soundscape.new()
	add_child(sound)
	sound.build(resolver, L.GREENHOUSE, Vector3(12.1, 0, 3.0), L.COTTAGE, L.NEST)
	diorama.ice_bath.splashed.connect(sound.play_splash)
	egg.life_sign.connect(_on_life_sign)
	egg.recalled.connect(func() -> void: hud.toast("The egg is back on the path."))
	if not resolver.overridden.is_empty():
		print("EggHouse: using custom overrides for ", resolver.overridden)
	var dev := DevTools.maybe_create(self)
	if dev:
		add_child(dev)


func _process(_delta: float) -> void:
	var v := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	player.intent_move = cam.flat_right() * v.x - cam.flat_forward() * v.y
	cam.key_rotate = Input.get_axis("cam_rotate_right", "cam_rotate_left")
	cam.key_zoom = Input.get_axis("cam_zoom_in", "cam_zoom_out")
	cam.key_tilt = Input.get_axis("cam_tilt_down", "cam_tilt_up")
	_update_station_messages()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("listen"):
		player.request_listen()
	elif event.is_action_pressed("recall_egg"):
		egg.recall_to(player.global_position, cam.flat_forward() if player.velocity.length() < 0.1 else player.velocity)
	elif event.is_action_pressed("toggle_help"):
		hud.toggle_help()
	elif event.is_action_pressed("toggle_ui"):
		hud.toggle_all()
	elif event.is_action_pressed("toggle_fullscreen"):
		var fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fs else DisplayServer.WINDOW_MODE_FULLSCREEN)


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


func _on_life_sign(kind: String) -> void:
	if player.global_position.distance_to(egg.global_position) > 9.0:
		return
	match kind:
		"knock":
			hud.toast("…tok tok…", 1.8)
		"murmur":
			hud.toast("A soft hum from inside the shell.", 2.2)
		"heartbeat":
			hud.toast("ba-dum … ba-dum …", 2.2)
		"wobble":
			hud.toast("The egg wobbles.", 1.6)
