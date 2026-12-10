class_name WildCreature
extends Node3D
## A wild animal out on an expedition: one of the homestead species, a
## small critter, or an old friend raised and released long ago (a
## reunion). It wanders, rests, nibbles and plays, reacts to the gardeners
## and slowly warms up to them. Nothing here can be hurt, caught or lost.
##
## Trust 0..1: greeting gently, offering a snack and simply standing quietly
## nearby raise it; rushing at a shy one makes it scurry off (no loss). At
## Balance-free thresholds: 0.5 it comes over by itself, 0.8 it's a friend.
## The host runs the behaviour; the guest only animates a mirror.

const FRIEND_TRUST := 0.8
const APPROACH_TRUST := 0.5

var expo: Node               # Expedition
var species := "fluffle"     # creature species or critter kind
var critter := false
var trait_name := ""
var seed_value := 0
var genes := {}
var reunion := {}            # scrapbook record of a released creature
var wild_name := ""
var trust := 0.2
var shy := 0.5
var befriended := false
var bred := false
var greeted_reunion := false
var home_pos := Vector3.ZERO
var model: Node3D            # CreatureModel or CritterModel
var height := 1.0
var state := "idle"
var puppet := false
var resolver: AssetResolver
var _t := 2.0
var _goal := Vector3.ZERO
var _speed := 1.0
var _yaw := 0.0
var _cool := {}
var _approach_cool := 0.0
var _emote: Sprite3D
var _label: Label3D
var _emote_t := 0.0
var _voice: AudioStreamPlayer3D
var _last_pos := Vector3.ZERO
var _move := 0.0
var _rng := RandomNumberGenerator.new()


func setup(sp: String, is_critter: bool, tr: String, sd: int, g: Dictionary, res: AssetResolver, rec := {}) -> void:
	species = sp
	critter = is_critter
	trait_name = tr
	seed_value = sd
	genes = g
	reunion = rec
	resolver = res
	_rng.seed = sd
	set_meta("net_dynamic", true)
	name = "Wild"
	if critter:
		var cm := CritterModel.new()
		cm.build(sp, sd)
		model = cm
		height = 1.0
	else:
		var m := CreatureModel.new()
		m.build(sp, sd, genes)
		model = m
		height = float(rec.get("height", _rng.randf_range(1.0, 1.5)))
		height = clampf(height, 0.6, 2.0)
		m.scale = Vector3.ONE * height
		m.size = height
	add_child(model)
	shy = {"timid": 0.8, "lazy": 0.45, "playful": 0.2, "mischievous": 0.3}.get(trait_name, 0.5)
	if critter:
		shy = 0.6
	if not reunion.is_empty():
		wild_name = str(reunion.get("name", ""))
		trust = 0.92
		befriended = true
	_speed = (1.6 if critter else 1.1 * float(Species.info(sp).get("speed", 1.0))) * (0.8 + 0.2 * height)
	_emote = Sprite3D.new()
	_emote.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_emote.no_depth_test = true
	_emote.pixel_size = 0.004
	_emote.visible = false
	_emote.position = Vector3(0, top_height() + 0.35, 0)
	add_child(_emote)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 30
	_label.outline_size = 10
	_label.pixel_size = 0.005
	_label.modulate = Color(1, 0.95, 0.85)
	_label.outline_modulate = Color(0.3, 0.2, 0.2)
	_label.position = Vector3(0, top_height() + 0.15, 0)
	_label.visible = false
	add_child(_label)
	_voice = AudioStreamPlayer3D.new()
	_voice.unit_size = 6.0
	_voice.max_distance = 30.0
	add_child(_voice)
	Interactable.attach(self, Vector3.ZERO, 1.2 + (0.0 if critter else height * 0.4), _action, _use, top_height() + 0.2)
	_refresh_label()


func top_height() -> float:
	return 0.55 if critter else height * 1.05


func display_label() -> String:
	if wild_name != "":
		return wild_name
	return ("wild " if not critter else "") + (CritterModel.display_name(species) if critter else Species.display_name(species)).to_lower()


## The parent description Breeding expects.
func as_parent() -> Dictionary:
	return {"name": display_label(), "species": species, "stage": 2, "trait": trait_name, "happy": 0.8, "trust": trust,
		"warmth": float(genes.get("warmth", 0.5)), "genes": genes, "favourite": ""}


# --- behaviour (host / single player) ---------------------------------------------------
func _ready() -> void:
	home_pos = global_position
	_last_pos = global_position
	_yaw = _rng.randf() * TAU
	_goal = global_position


func _process(delta: float) -> void:
	_emote_tick(delta)
	if puppet:
		_puppet_tick(delta)
		return
	var terrain := DestTerrain.current
	if terrain == null:
		return
	_t -= delta
	_approach_cool = maxf(0.0, _approach_cool - delta)
	for k in _cool.keys():
		_cool[k] = float(_cool[k]) - delta
	var near: Node3D = null
	var d := 99.0
	for p in get_tree().get_nodes_in_group("gardeners"):
		var dd := (p as Node3D).global_position.distance_to(global_position)
		if dd < d:
			d = dd
			near = p
	var p_speed := 0.0
	if near and near is CharacterBody3D:
		var v := (near as CharacterBody3D).velocity
		p_speed = Vector2(v.x, v.z).length()
	# quiet company slowly earns trust: shy ones warm up over time
	if near and d < 3.4 and p_speed < 0.3 and state != "flee":
		_add_trust(delta * 0.01 * (1.2 - shy))
	if near and trust < 0.32 and d < 2.4 and p_speed > 2.0 and state != "flee":
		var away := global_position - near.global_position
		away.y = 0.0
		_go(global_position + away.normalized() * 3.5, "flee", 2.5)
		_show_emote("trust", 1.2)
		voice("startle")
	elif near and trust >= APPROACH_TRUST and d > 1.9 and d < 7.0 and _approach_cool <= 0.0 and state in ["idle", "wander", "rest"]:
		_approach_cool = 9.0
		_go(near.global_position, "approach", 5.0)
	var moving := state in ["wander", "flee", "approach"]
	if moving:
		var to := _goal - global_position
		to.y = 0.0
		var stop := 1.5 if state == "approach" else 0.2
		if to.length() <= stop or _t <= 0.0:
			if state == "approach":
				_set_pose("happy")
				state = "greet"
				_t = 2.0
				_show_emote("heart" if befriended else "note", 1.6)
				voice("happy")
			else:
				_idle()
		else:
			var spd := _speed * (1.8 if state == "flee" else 1.0)
			var step := to.normalized() * minf(spd * delta, to.length())
			var nxt := global_position + step
			if terrain.inside_margin(nxt.x, nxt.z) > 1.2 and terrain.pond_at(nxt.x, nxt.z) < 0:
				global_position = Vector3(nxt.x, terrain.height_at(nxt.x, nxt.z), nxt.z)
				_yaw = lerp_angle(_yaw, atan2(to.x, to.z), clampf(delta * 6.0, 0.0, 1.0))
			else:
				_idle()
	elif _t <= 0.0:
		_decide()
	if near and state in ["idle", "greet"] and d < 4.0:
		var to_p := near.global_position - global_position
		_yaw = lerp_angle(_yaw, atan2(to_p.x, to_p.z), clampf(delta * 2.5, 0.0, 1.0))
	model.rotation.y = _yaw
	var walk := 1.0 if moving else 0.0
	_animate(delta, walk)


func _decide() -> void:
	var r := _rng.randf()
	var lazy := 0.25 if trait_name == "lazy" else 0.0
	var playful := 0.2 if trait_name == "playful" else 0.0
	if r < 0.45 - lazy:
		var a := _rng.randf() * TAU
		var rad := _rng.randf_range(1.5, 4.5)
		var g := home_pos + Vector3(cos(a) * rad, 0, sin(a) * rad)
		_go(g, "wander", 7.0)
	elif r < 0.6:
		_set_pose("eat")
		state = "eat"
		_t = _rng.randf_range(3.0, 6.0)
	elif r < 0.72 + playful:
		_set_pose("play")
		state = "play"
		_t = _rng.randf_range(2.0, 4.0)
		if _rng.randf() < 0.5:
			voice("happy")
	elif r < 0.85 + lazy:
		_set_pose("sleep")
		state = "rest"
		_t = _rng.randf_range(5.0, 10.0)
	else:
		_idle()


func _go(target: Vector3, st: String, timeout: float) -> void:
	_goal = target
	state = st
	_t = timeout
	_set_pose("idle")


func _idle() -> void:
	state = "idle"
	_set_pose("idle")
	_t = _rng.randf_range(1.5, 4.0)


func _set_pose(p: String) -> void:
	model.set("pose", p)


func _animate(delta: float, walk: float) -> void:
	model.set("mood", clampf(trust * 2.0 - 0.5, -0.3, 1.0))
	if model is CreatureModel:
		(model as CreatureModel).animate(delta, walk)
	else:
		(model as CritterModel).animate(delta, walk)


# --- trust and friendship ---------------------------------------------------------------
func _add_trust(v: float) -> void:
	var before := trust
	trust = clampf(trust + v, 0.0, 1.0)
	if not befriended and before < FRIEND_TRUST and trust >= FRIEND_TRUST:
		befriended = true
		_refresh_label()
		_show_emote("heart", 3.0)
		voice("happy")
		if expo:
			expo.on_befriended(self)


func _refresh_label() -> void:
	if wild_name != "":
		_label.text = "%s\nremembers you!" % wild_name
		_label.visible = true
	elif befriended:
		_label.text = "Friendly %s" % display_label().trim_prefix("wild ")
		_label.visible = true


func _action(p: Node) -> String:
	if expo == null:
		return ""
	if not reunion.is_empty() and not greeted_reunion:
		return "Say hello to %s" % wild_name
	var intro: String = expo.introduce_prompt(self)
	if intro != "":
		return intro
	if befriended:
		return "Pet %s" % ("the " + display_label().trim_prefix("wild ") if wild_name == "" else wild_name)
	if float(_cool.get(p, 0.0)) > 0.0:
		return "(The %s is watching you)" % display_label()
	var snack: String = expo.snack_for(self)
	if snack != "" and trust >= 0.15:
		return "Offer %s" % Loot.item_name(snack).to_lower()
	return "Greet the %s gently" % display_label()


func _use(p: Node) -> void:
	if expo == null:
		return
	var who := p as Node3D
	if who:
		(p as Player).face_towards(global_position)
		var to := who.global_position - global_position
		_yaw = atan2(to.x, to.z)
	if not reunion.is_empty() and not greeted_reunion:
		greeted_reunion = true
		(p as Player).play_action("wave", 1.0)
		_set_pose("happy")
		state = "greet"
		_t = 3.0
		_show_emote("heart", 3.5)
		voice("happy")
		expo.on_reunion(self, p)
		return
	if expo.introduce_prompt(self) != "":
		expo.introduce(self, p)
		return
	if befriended:
		(p as Player).play_action("pet", 1.0)
		_set_pose("happy")
		state = "greet"
		_t = 2.0
		_show_emote("heart", 2.0)
		voice("happy")
		_add_trust(0.02)
		return
	if float(_cool.get(p, 0.0)) > 0.0:
		return
	_cool[p] = 3.0
	var snack: String = expo.snack_for(self)
	if snack != "" and trust >= 0.15:
		expo.use_snack(snack)
		(p as Player).play_action("work", 0.8)
		_set_pose("eat")
		state = "eat"
		_t = 3.0
		_show_emote("food", 2.0)
		_add_trust(0.3 * (1.2 - shy * 0.5))
		expo.say_to(p, "The %s nibbles the %s happily." % [display_label(), Loot.item_name(snack).to_lower()])
	else:
		(p as Player).play_action("wave", 0.8)
		var gain := 0.16 * (1.15 - shy)
		_add_trust(gain)
		if trust < 0.35:
			_show_emote("trust", 1.6)
			expo.say_to(p, "The %s eyes you shyly. Give it time, or a snack." % display_label())
		else:
			_show_emote("note", 1.6)
			voice("happy")
			_set_pose("happy")
			state = "greet"
			_t = 1.6


## A family moment: both creatures play and something lovely is left behind.
func celebrate() -> void:
	_set_pose("play")
	state = "greet"
	_t = 4.0
	_show_emote("heart", 4.0)
	voice("happy")
	NetSync.fx(self, "celebrate")


# --- mirror (guest) ---------------------------------------------------------------------
func net_puppet() -> void:
	puppet = true


func net_state() -> Dictionary:
	return {"po": str(model.get("pose")), "tr": Net.q(trust, 0.02), "bf": befriended, "gr": greeted_reunion, "br": bred}


func net_apply(d: Dictionary) -> void:
	_set_pose(str(d.get("po", "idle")))
	trust = float(d.get("tr", trust))
	greeted_reunion = bool(d.get("gr", greeted_reunion))
	bred = bool(d.get("br", bred))
	var bf := bool(d.get("bf", befriended))
	if bf != befriended:
		befriended = bf
		_refresh_label()


func _puppet_tick(delta: float) -> void:
	var moved := global_position - _last_pos
	moved.y = 0.0
	_last_pos = global_position
	var spd := moved.length() / maxf(delta, 0.001)
	_move = lerpf(_move, 1.0 if spd > 0.15 else 0.0, clampf(delta * 8.0, 0.0, 1.0))
	if spd > 0.15:
		_yaw = lerp_angle(_yaw, atan2(moved.x, moved.z), clampf(delta * 8.0, 0.0, 1.0))
	model.rotation.y = _yaw
	_animate(delta, _move)


# --- little expressions -----------------------------------------------------------------
func _show_emote(icon: String, seconds: float) -> void:
	_emote.texture = Icons.get_icon(icon)
	_emote.visible = true
	_emote_t = seconds
	NetSync.fx(self, "_show_emote", [icon, seconds])


func _emote_tick(delta: float) -> void:
	if _emote_t > 0.0:
		_emote_t -= delta
		_emote.position.y = top_height() + 0.35 + sin(_emote_t * 4.0) * 0.04
		if _emote_t <= 0.0:
			_emote.visible = false


func voice(kind: String) -> void:
	if resolver == null:
		return
	var key := ("critter_" + species) if critter else Species.voice_of(species) + "_" + ("happy" if kind != "startle" else "sad")
	var s := resolver.get_audio(key)
	if s == null:
		return
	_voice.stream = s
	_voice.pitch_scale = (1.25 if critter else lerpf(1.1, 0.8, clampf(height - 0.8, 0.0, 1.0))) * _rng.randf_range(0.94, 1.06)
	_voice.volume_db = -8.0
	_voice.play()
