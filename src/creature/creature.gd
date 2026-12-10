class_name Creature
extends AnimatableBody3D
## The hatched creature. A small state machine with weighted decisions:
## needs pull it towards the bowl, trough, bed and potty patch; its inherent
## personality (CreatureMind trait) and its learned skills decide whether it
## does the sensible thing or something silly instead. Commands (come, stay,
## bed) are obeyed by chance; a pet or a treat within the reward window
## after obeying reinforces the skill. Routines (eating from the bowl,
## sleeping in bed, using the potty patch, holding still for grooming)
## reinforce a little on their own.
##
## Nothing here assumes a single gardener: every interaction takes the
## gardener that performed it, and the creature looks for the nearest one.

signal said(text: String)
signal stage_changed(stage: int)
signal stomped(strength: float, pos: Vector3)

const L := preload("res://src/world/layout.gd")
const STAGES := ["Hatchling", "Juvenile", "Adult", "Fully grown"]

var species_id := "fluffle"
var creature_seed := 0
var creature_name := "Pip"
var mind: CreatureMind
var needs := CreatureNeeds.new()
var growth := 0.0
var model: CreatureModel
var nav: NavGrid
var home: Node              # Homestead
var resolver: AssetResolver
var scripted := false       # true while a cinematic controls the creature
var grounded := true        # false while carried (balloon basket)
var state := "idle"
var favourite := "carrot"
var disliked := "turnip"
## Inherited looks and leanings (Milestone 004): see CreatureLook and
## Breeding. Set before setup(); empty for ordinary creatures.
var genes := {}
var carrying := {}           # an item held in the mouth (helping or pilfering)
## Current weather ("sun", "overcast", "rain", "frost", "fog", "wind"), set
## by the weather system; warmth lovers and cool lovers react to it.
static var weather := "overcast"
var stats := {"commands": 0, "obeyed": 0, "rewarded": 0, "pranks": 0, "potty_misses": 0, "bowl_meals": 0, "snatches": 0}

var _rng := RandomNumberGenerator.new()
var _t := 0.0                # time in current state
var _dur := 0.0
var _path := PackedVector3Array()
var _goal := Vector3.ZERO
var _arrive_dist := 0.4
var _on_arrive := Callable()
var _on_done := Callable()
var _speed_mul := 1.0
var _decide_in := 1.5
var _yaw := 0.0
var _chase: Node3D = null
var _follow: Node3D = null
var _reward := {}            # {"skill": s, "until": t}
var _digest := -1.0
var _potty_due := false
var _pet_heat := 0.0
var _clock := 0.0
var _bubble_t := 6.0
var _height := 0.0
var _stage := 0
var _voice: AudioStreamPlayer3D
var _step: AudioStreamPlayer3D
var _shape: CollisionShape3D
var _sphere := SphereShape3D.new()
var _emote: Sprite3D
var _emote_label: Label3D
var _emote_t := 0.0
var _repath_t := 0.0
var _blocked_t := 0.0
var _in_bed := false
var _snatch_cool := 0.0
var _prank_cool := 20.0
var _carry_visual: Node3D


func setup(species: String, nm: String, trait_name: String, seed_value: int, res: AssetResolver, grid: NavGrid, homestead: Node) -> void:
	species_id = species
	creature_name = nm
	set_meta("net_dynamic", true)
	creature_seed = seed_value
	resolver = res
	nav = grid
	home = homestead
	_rng.seed = seed_value
	mind = CreatureMind.new(trait_name, seed_value)
	needs.appetite = Species.info(species).get("appetite", {})
	favourite = Items.VEG_KINDS[_rng.randi() % Items.VEG_KINDS.size()]
	disliked = favourite
	while disliked == favourite and Items.VEG_KINDS.size() > 1:
		disliked = Items.VEG_KINDS[_rng.randi() % Items.VEG_KINDS.size()]
	# personality tunes the species' base rhythm
	var ap: Dictionary = Species.info(species).get("appetite", {}).duplicate()
	ap["hunger"] = float(ap.get("hunger", 1.0)) * lerpf(0.8, 1.3, mind.facet("appetite"))
	ap["rest"] = float(ap.get("rest", 1.0)) * lerpf(0.85, 1.2, mind.facet("sleepy"))
	ap["clean"] = lerpf(1.25, 0.8, mind.facet("tidy"))
	ap["trust"] = lerpf(0.7, 1.4, mind.facet("cuddly"))
	needs.appetite = ap
	if str(genes.get("fav", "")) in Items.VEG_KINDS:
		favourite = str(genes["fav"])
		if disliked == favourite:
			disliked = Items.VEG_KINDS[(Items.VEG_KINDS.find(favourite) + 1) % Items.VEG_KINDS.size()]
	match str(genes.get("temp", "")):
		"warm":
			mind.facets["warmth"] = maxf(float(mind.facets.get("warmth", 0.5)), 0.82)
		"cool":
			mind.facets["warmth"] = minf(float(mind.facets.get("warmth", 0.5)), 0.18)
	collision_layer = 64
	collision_mask = 0
	sync_to_physics = false
	name = "Creature"
	model = CreatureModel.new()
	model.build(species, seed_value, genes)
	add_child(model)
	_shape = CollisionShape3D.new()
	_shape.shape = _sphere
	add_child(_shape)
	_voice = AudioStreamPlayer3D.new()
	_voice.bus = "Master"
	_voice.unit_size = 8.0
	_voice.max_distance = 45.0
	add_child(_voice)
	_step = AudioStreamPlayer3D.new()
	_step.unit_size = 6.0
	_step.max_distance = 40.0
	add_child(_step)
	_emote = Sprite3D.new()
	_emote.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_emote.no_depth_test = true
	_emote.render_priority = 5
	_emote.pixel_size = 0.0045
	_emote.visible = false
	add_child(_emote)
	_emote_label = Label3D.new()
	_emote_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_emote_label.no_depth_test = true
	_emote_label.font_size = 64
	_emote_label.outline_size = 14
	_emote_label.modulate = Color(1, 1, 1)
	_emote_label.outline_modulate = Color(0.25, 0.18, 0.2)
	_emote_label.pixel_size = 0.006
	_emote_label.visible = false
	add_child(_emote_label)
	_apply_size(true)
	Interactable.attach(self, Vector3.ZERO, 1.6, _action_for, _use_by, 1.2)


# --- public API ---------------------------------------------------------------
func height() -> float:
	return Balance.HEIGHT_HATCHLING + (Balance.HEIGHT_FULL - Balance.HEIGHT_HATCHLING) * pow(growth, 1.6)


func radius() -> float:
	return clampf(height() * 0.4, 0.2, 2.1)


func stage() -> int:
	if growth >= Balance.STAGE_FULL:
		return 3
	if growth >= Balance.STAGE_ADULT:
		return 2
	if growth >= Balance.STAGE_JUVENILE:
		return 1
	return 0


func stage_name() -> String:
	return STAGES[stage()]


func is_big() -> bool:
	return height() > 1.7


func is_asleep() -> bool:
	return state == "sleep"


func set_growth(g: float) -> void:
	growth = clampf(g, 0.0, 1.0)
	_apply_size(true)
	_check_stage()


func top_position() -> Vector3:
	return global_position + Vector3(0, height() * 1.05, 0)


func voice(kind: String, volume := 0.0) -> void:
	var s := resolver.get_audio(Species.voice_of(species_id) + "_" + kind) if resolver else null
	if s == null:
		return
	_voice.stream = s
	_voice.pitch_scale = lerpf(1.12, 0.72, growth) * _rng.randf_range(0.95, 1.05)
	_voice.volume_db = volume - 4.0 + growth * 3.0
	_voice.play()
	model.talk = 1.0
	NetSync.fx(self, "voice", [kind, volume])


func sfx(sound: String, volume := 0.0, pitch := 1.0) -> void:
	var s := resolver.get_audio(sound) if resolver else null
	if s == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = volume
	p.pitch_scale = pitch
	p.unit_size = 7.0
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	NetSync.fx(self, "sfx", [sound, volume, pitch])


func show_emote(icon: String, seconds := 2.0) -> void:
	_emote_label.visible = false
	_emote.texture = Icons.get_icon(icon)
	_emote.visible = true
	_emote_t = seconds
	NetSync.fx(self, "show_emote", [icon, seconds])


func show_text_emote(text: String, seconds := 2.0, col := Color(1, 1, 1)) -> void:
	_emote.visible = false
	_emote_label.text = text
	_emote_label.modulate = col
	_emote_label.visible = true
	_emote_t = seconds
	if not text.begins_with("z z"):
		NetSync.fx(self, "show_text_emote", [text, seconds, col])


## A short facial expression (mischief, disgust, surprise), echoed to guests.
func express(kind: String, seconds := 1.6) -> void:
	model.express(kind, seconds)
	NetSync.fx(self, "express", [kind, seconds])


## A gardener gives affection. Returns true if it was welcome.
func pet(by: Node3D) -> bool:
	if scripted:
		return false
	_face(by.global_position)
	if state == "sleep":
		needs.cheer(0.03)
		show_emote("heart", 1.2)
		say_once("%s sighs happily in its sleep." % creature_name)
		return true
	if needs.trust < 0.2 and mind.timidity > 0.6 and _rng.randf() < 0.5:
		show_text_emote("!", 1.2)
		voice("sad", -4.0)
		_go(global_position + (global_position - by.global_position).normalized() * 2.0, 1.4, Callable())
		say_once("%s is still a little shy. Keep being gentle." % creature_name)
		needs.trust = minf(1.0, needs.trust + 0.01)
		return false
	var cuddly := mind.facet("cuddly")
	if cuddly < 0.3 and _pet_heat > 0.5 and _rng.randf() < 0.5:
		show_text_emote("hmph", 1.4, Color(0.9, 0.9, 1.0))
		express("disgust", 1.2)
		_go(global_position + (global_position - by.global_position).normalized() * 2.5, 1.0, Callable())
		if mind.discover("cuddly", "likes a little personal space"):
			say_once("%s has had enough cuddles for now. It likes a little personal space." % creature_name)
		return false
	var gain := 0.12 / (1.0 + _pet_heat) * lerpf(0.7, 1.4, cuddly)
	_pet_heat += 0.6
	if cuddly > 0.7 and mind.discover("cuddly", "leans into every cuddle"):
		say_once("%s leans into the cuddle and won't let go. A real cuddle-bug." % creature_name)
	needs.cheer(gain)
	needs.trust = minf(1.0, needs.trust + 0.025 * (1.0 - needs.trust * 0.5) / (1.0 + _pet_heat * 0.3))
	show_emote("heart", 1.6)
	voice("happy")
	sfx("pet", -6.0)
	_reward_check(true)
	if state in ["idle", "sit", "stay", "beg", "react"]:
		_act("happy", 1.4, Callable(), true)
	return true


## Hand-feeding: also counts as a treat for the reward window.
func feed_by_hand(by: Node3D, item: Dictionary) -> void:
	_face(by.global_position)
	var was_begging := state == "beg"
	_eat_item(item, false)
	needs.trust = minf(1.0, needs.trust + 0.03)
	if was_begging:
		mind.reinforce("wait", Balance.TRAIN_REWARDED * 0.6)
	_reward_check(true)


## Brushing or washing.
func groom(by: Node3D, kind: String) -> void:
	_face(by.global_position)
	var chance := mind.obey_chance("groom", needs.trust, needs.happy) + 0.15 + (mind.facet("tidy") - 0.5) * 0.3
	if state == "sleep":
		chance += 0.2
	if mind.roll(chance):
		needs.clean = minf(1.0, needs.clean + (0.5 if kind == "wash" else 0.35))
		needs.trust = minf(1.0, needs.trust + 0.03)
		needs.cheer(0.05)
		mind.reinforce("groom", Balance.ROUTINE_GAIN * 2.0)
		_open_reward("groom")
		if mind.facet("tidy") > 0.68 and mind.discover("tidy", "adores being brushed"):
			say_once("%s closes its eyes and purrs through the whole grooming. It adores being clean." % creature_name)
		show_emote("clean", 1.8)
		sfx("wash" if kind == "wash" else "brush", -3.0)
		_act("groom", 2.2, Callable(), true)
		if kind == "wash":
			voice("happy", -3.0)
	else:
		needs.clean = minf(1.0, needs.clean + 0.1)
		sfx("wash" if kind == "wash" else "brush", -6.0)
		voice("playful")
		show_text_emote("!?", 1.4)
		say_once("%s wriggles free mid-%s. Reward it when it holds still!" % [creature_name, "bath" if kind == "wash" else "brush"])
		_go(nav.random_point(_rng, global_position, 3.5, is_big()), 1.8, Callable())


## Commands from a gardener: "come", "stay", "bed".
func command(by: Node3D, cmd: String) -> void:
	if scripted:
		return
	stats["commands"] += 1
	var skill := cmd
	var chance := mind.obey_chance(skill, needs.trust, needs.happy)
	if state == "sleep" and cmd != "bed":
		chance *= 0.4
	var obeyed := mind.roll(chance)
	mind.note_command(skill, obeyed)
	if not obeyed and cmd != "bed" and state != "sleep" and mind.facet("sleepy") > 0.55 and _rng.randf() < 0.35:
		_fake_sleep()
		return
	if not obeyed:
		show_text_emote("?", 1.6, Color(1, 0.95, 0.7))
		var excuses := {
			"come": "%s pretends not to hear you.",
			"stay": "%s has other plans.",
			"bed": "%s is not sleepy. Not even a little bit.",
		}
		say_once(excuses.get(cmd, "%s ignores you.") % creature_name)
		if mind.mischief > 0.6 and state != "sleep" and _rng.randf() < 0.5:
			_start_zoomies()
		return
	stats["obeyed"] += 1
	show_text_emote("!", 1.2, Color(1, 0.9, 0.4))
	voice("happy", -4.0)
	match cmd:
		"come":
			_follow = by
			_go(by.global_position, 1.35, func() -> void:
				_face(by.global_position)
				_open_reward("come")
				_act("sit", 3.0, Callable()), maxf(1.1, radius() + 0.9))
		"stay":
			_path.clear()
			_open_reward("stay")
			_act("stay", 18.0, func() -> void: mind.reinforce("stay", Balance.ROUTINE_GAIN))
		"bed":
			_go_to_bed(true)


## Someone put food in the bowl: a creature that waited politely learns.
func notice_food_served() -> void:
	if scripted:
		return
	if state == "beg":
		mind.reinforce("wait", Balance.TRAIN_REWARDED * 0.6)
		show_emote("sparkle", 1.2)
	if needs.hunger < 0.8 and state in ["idle", "beg", "sit", "walk"] and _follow == null:
		_go(home.bowl.approach_point(global_position), 1.2, _eat_bowl, 0.5 + radius() * 0.6)


## A ball/toy was thrown nearby; playful creatures chase it.
func notice_throw(ball: Node3D) -> void:
	if scripted or state in ["sleep", "eat", "drink", "stay"]:
		return
	var keen := 0.35 + mind.play_drive * 0.6 + (needs.happy - 0.5) * 0.3 - (0.4 if needs.rest < 0.2 else 0.0)
	if _rng.randf() < keen:
		_chase = ball
		voice("playful")
		show_emote("note", 1.4)
		_set_state("chase")


# --- frame update -------------------------------------------------------------
func _physics_process(delta: float) -> void:
	if model == null:
		return
	if Net.is_client():
		_puppet_process(delta)
		return
	_clock += delta
	_t += delta
	var sim := Balance.scaled(delta)
	_pet_heat = maxf(0.0, _pet_heat - delta * 0.15)
	_snatch_cool = maxf(0.0, _snatch_cool - delta)
	if not scripted:
		_simulate(sim)
		_think(delta)
	var moving := _move(delta)
	var footfall := model.animate(delta, moving)
	model.mood = clampf((needs.happy - 0.45) * 2.2, -1.0, 1.0)
	if footfall:
		_footstep()
	_update_emote(delta)


func _simulate(sim: float) -> void:
	var company := false
	for p in _players():
		if p.global_position.distance_to(global_position) < 7.0:
			company = true
	needs.asleep = state == "sleep"
	_prank_cool -= sim
	needs.step(sim, growth, {"rest_mul": 1.0 + (0.35 * Economy.lvl("sleeping") if _in_bed else 0.0), "playing": state in ["chase", "zoomies", "play"], "mess_nearby": home.droppings_near(global_position, 6.0) > 0 if home else false, "company": company})
	var rate := 0.45 + 0.85 * needs.wellbeing()
	var before := stage()
	growth = minf(1.0, growth + sim / Balance.GROWTH_SECONDS * rate)
	_apply_size(false)
	if stage() != before:
		_check_stage()
	if _digest >= 0.0:
		_digest -= sim
		if _digest < 0.0:
			_potty_due = true
	if not _reward.is_empty() and _clock > float(_reward["until"]):
		mind.reinforce(_reward["skill"], Balance.TRAIN_UNREWARDED)
		_reward = {}


func _apply_size(force: bool) -> void:
	var h := height()
	if not force and absf(h - _height) < 0.01:
		return
	_height = h
	model.scale = Vector3.ONE * h
	model.size = h
	_sphere.radius = radius()
	_shape.position = Vector3(0, minf(radius(), h * 0.5), 0)
	_emote.position = Vector3(0, h * 1.15 + 0.35, 0)
	_emote_label.position = _emote.position
	var it := get_node_or_null("Interactable") as Interactable
	if it:
		it.radius = radius() + 1.2
		it.prompt_height = h * 1.1 + 0.2


func _check_stage() -> void:
	var s := stage()
	if s != _stage:
		var grew := s > _stage
		_stage = s
		if grew:
			stage_changed.emit(s)
			sfx("stage_up", -2.0)
			show_emote("sparkle", 2.5)
			express("surprise", 1.5)


func _move(delta: float) -> float:
	if _path.is_empty():
		_align_ground(delta)
		return 0.0
	var target := _path[0]
	var pos := global_position
	var flat := Vector3(target.x - pos.x, 0, target.z - pos.z)
	var last := _path.size() == 1
	var reach := _arrive_dist if last else 0.35
	if flat.length() < reach:
		_path.remove_at(0)
		if _path.is_empty():
			_arrived()
		return 0.4
	var base_speed := 1.15 * float(Species.info(species_id).get("speed", 1.0)) * (0.75 + 0.5 * sqrt(height()))
	var spd := base_speed * _speed_mul
	# give way to gardeners standing in the way
	for p in _players():
		var to_p: Vector3 = p.global_position - pos
		to_p.y = 0
		if to_p.length() < radius() + 0.55 and to_p.dot(flat) > 0.0:
			_blocked_t += delta
			if _blocked_t < 1.2:
				spd *= 0.1
	if spd > 0.5 * base_speed:
		_blocked_t = maxf(0.0, _blocked_t - delta)
	var step := flat.normalized() * minf(spd * delta, flat.length())
	var np := pos + step
	if grounded:
		np.y = L.height_at(np.x, np.z)
	global_position = np
	var want := atan2(step.x, step.z)
	_yaw = lerp_angle(_yaw, want, clampf(delta * 6.0, 0.0, 1.0))
	rotation.y = _yaw
	return clampf(spd / (base_speed * 1.2), 0.3, 1.0)


func _align_ground(_delta: float) -> void:
	if not grounded:
		return
	var p := global_position
	var gy := L.height_at(p.x, p.z)
	if absf(p.y - gy) > 0.01:
		global_position.y = gy
	rotation.y = _yaw


func _footstep() -> void:
	var h := height()
	var s := resolver.get_audio("step_big" if h > 1.6 else "step_small") if resolver else null
	if s:
		_step.stream = s
		_step.pitch_scale = clampf(1.4 - h * 0.15, 0.6, 1.4) * _rng.randf_range(0.93, 1.07)
		_step.volume_db = -14.0 + minf(h, 5.0) * 2.5
		_step.play()
	if h > 3.2:
		stomped.emit(clampf((h - 3.0) * 0.12, 0.0, 0.3), global_position)


func _update_emote(delta: float) -> void:
	if _emote_t > 0.0:
		_emote_t -= delta
		var bob := sin(_clock * 4.0) * 0.05
		_emote.position.y = height() * 1.15 + 0.35 + bob
		_emote_label.position.y = _emote.position.y
		if _emote_t <= 0.0:
			_emote.visible = false
			_emote_label.visible = false
	if state == "sleep" and _emote_t <= 0.0:
		show_text_emote("z z z", 2.5, Color(0.8, 0.88, 1.0))
	# thought bubble for the most pressing need, now and then
	_bubble_t -= delta
	if _bubble_t <= 0.0 and not scripted and Net.simulates():
		_bubble_t = _rng.randf_range(9.0, 15.0)
		var n := needs.most_urgent()
		if n != "" and state != "sleep" and _emote_t <= 0.0:
			show_emote({"hunger": "hunger", "thirst": "thirst", "rest": "rest", "clean": "clean", "happy": "sad"}.get(n, "cloud"), 3.0)
			if n == "hunger" and _rng.randf() < 0.6:
				voice("hungry", -3.0)
			elif n == "happy" and _rng.randf() < 0.5:
				voice("sad", -4.0)
			elif n == "rest" and _rng.randf() < 0.5:
				voice("sleepy", -5.0)


# --- thinking -----------------------------------------------------------------
func _think(delta: float) -> void:
	match state:
		"idle":
			_decide_in -= delta
			model.pose = "idle"
			_watch_players()
			if _decide_in <= 0.0:
				_decide()
		"walk":
			model.pose = "idle"
			if _follow and is_instance_valid(_follow):
				_repath_t -= delta
				if _repath_t <= 0.0 and _path.size() > 0:
					_repath_t = 0.7
					_path = nav.find_path(global_position, _follow.global_position, is_big())
			if _t > 40.0:
				_path.clear()
				_set_state("idle")
		"chase":
			_think_chase(delta)
		"zoomies":
			model.pose = "play"
			if _path.is_empty():
				if _t > _dur:
					_set_state("idle")
				else:
					_path = nav.find_path(global_position, nav.random_point(_rng, global_position, 6.0, is_big()), is_big())
					_speed_mul = 2.3
			if _rng.randf() < delta * 0.5:
				voice("playful", -2.0)
		"sleep":
			model.pose = "sleep"
			if needs.rest >= 0.97 or _t > 240.0:
				_wake()
		"fakesleep":
			model.pose = "sleep"
			if _t > _dur:
				show_text_emote("…!", 1.2, Color(1, 0.95, 0.7))
				_set_state("idle")
		"beg":
			model.pose = "beg"
			_watch_players()
			_check_snatch_or_wait()
			if _t > _dur:
				_set_state("idle")
		_:
			# timed actions: eat, drink, sit, stay, happy, sad, groom, play, react, poop
			if _dur > 0.0 and _t >= _dur:
				var cb := _on_done
				_on_done = Callable()
				_set_state("idle")
				if cb.is_valid():
					cb.call()
	# notice gardeners carrying food
	if state in ["idle", "walk"] and _follow == null and needs.hunger < 0.7:
		_check_snatch_or_wait()


func _decide() -> void:
	_decide_in = _rng.randf_range(2.0, 5.0)
	_follow = null
	_speed_mul = 1.0
	if not carrying.is_empty():
		_drop_carry()
	var n := needs
	if _potty_due:
		_go_potty()
		return
	if n.rest < 0.22:
		_go_to_bed(false)
		return
	var hungry := n.hunger < Balance.NEED_LOW
	var thirsty := n.thirst < Balance.NEED_LOW
	# mischief, weighted by personality and (lack of) manners
	if _comfort_check():
		return
	var toys: Array = home.toys()
	if _prank_cool <= 0.0:
		var ctx := {
			"hungry": hungry,
			"ripe_veg": home.ripe_plot(global_position) != null,
			"knockables": home.random_knockable(global_position, 14.0) != null,
			"tired": n.rest < 0.4,
			"lonely": n.happy < 0.45,
			"tool": home.loose_item(global_position, 16.0, ["bucket", "brush", "scoop"], false) != null,
			"dig": home.growing_plot(global_position) != null,
			"bowl_food": home.bowl.has_food() and not hungry,
			"growth": growth,
			"sleep_lvl": Economy.lvl("sleeping"),
		}
		# a playground gives boundless energy somewhere harmless to go
		var outlet := 0.8 if not toys.is_empty() else 1.0
		if _rng.randf() < mind.misbehave_chance(n.happy, n.trust) * 0.55 * outlet:
			var prank := mind.choose_prank(ctx)
			if prank != "" and _do_prank(prank):
				if prank != "whine":
					sfx("mischief", -9.0)
					express("mischief", 2.2)
				_prank_cool = _rng.randf_range(18.0, 40.0) * (1.4 - mind.mischief * 0.6)
				return
	if _help_check():
		return
	if thirsty and n.thirst <= n.hunger:
		if home.trough.has_water():
			_go(home.trough.approach_point(global_position), 1.1, _drink_trough, 0.5 + radius() * 0.6)
		else:
			_whine("thirst")
		return
	if hungry:
		if home.bowl.has_food() and mind.roll(0.45 + 0.55 * mind.skill("bowl")):
			_go(home.bowl.approach_point(global_position), 1.1, _eat_bowl, 0.5 + radius() * 0.6)
		elif home.bowl.has_food():
			# dawdles first, then gets there
			_go(nav.random_point(_rng, global_position, 3.0, is_big()), 0.9, func() -> void:
				_go(home.bowl.approach_point(global_position), 1.0, _eat_bowl, 0.5 + radius() * 0.6))
		else:
			_whine("hunger")
		return
	if n.clean < 0.25 and _rng.randf() < 0.3:
		_act("sad", 2.0, Callable())
		show_emote("clean", 2.5)
		say_once("%s feels a bit grubby. A brush or a wash would help." % creature_name)
		return
	if n.rest < 0.45 and mind.laziness > 0.5 and _rng.randf() < 0.4:
		_go_to_bed(false)
		return
	if n.clean < 0.45 and mind.facet("tidy") > 0.65 and _rng.randf() < 0.3:
		needs.clean = minf(1.0, needs.clean + 0.06)
		_act("groom", 2.6, Callable())
		if mind.discover("tidy", "keeps itself spotless"):
			say_once("%s licks its paws and tidies itself up. It hates being grubby." % creature_name)
		return
	if mind.facet("tidy") < 0.35 and n.clean > 0.3 and _rng.randf() < 0.07:
		needs.clean = maxf(0.0, needs.clean - 0.18)
		needs.cheer(0.06)
		show_text_emote("*roll*", 1.8, Color(0.85, 0.7, 0.5))
		voice("playful", -3.0)
		_act("play", 2.4, Callable())
		if mind.discover("tidy", "loves rolling in the dirt"):
			say_once("%s rolls around in the dirt, utterly delighted. So much for the bath." % creature_name)
		return
	var w := {
		"wander": 1.0,
		"sit": 0.5 + mind.laziness,
		"visit": 0.4 + n.trust * 1.2 - mind.timidity * 0.4 + (mind.facet("cuddly") - mind.facet("independent")) * 0.5,
		"play": (0.2 + mind.play_drive) * (0.6 + mind.facet("energy") * 0.8) * (1.0 if n.rest > 0.4 else 0.2),
		"sniff": 0.5,
		"toy": (0.25 + mind.facet("energy") * 0.5 + mind.facet("independent") * 0.5 + mind.manners() * 0.3) * (1.0 if n.rest > 0.35 and not toys.is_empty() else 0.0),
		"bask": 0.35 if (mind.likes_warm() or mind.likes_cool()) else 0.0,
	}
	match mind.weighted_pick(w):
		"wander":
			_go(nav.random_point(_rng, global_position, 7.0, is_big()), 0.8, Callable())
		"sit":
			_act("sit", _rng.randf_range(3.0, 7.0), Callable())
		"visit":
			var p := _nearest_player()
			if p:
				_go(p.global_position, 1.0, func() -> void:
					_face(p.global_position)
					_act("happy" if n.happy > 0.55 else "sit", 1.8, Callable())
					if _rng.randf() < 0.5:
						voice("happy", -4.0), radius() + 1.3)
			else:
				_act("sit", 3.0, Callable())
		"toy":
			_use_toy(toys[_rng.randi() % toys.size()])
		"bask":
			var warm := mind.likes_warm()
			_go(nav.random_point(_rng, home.comfort_spot(warm), 1.2, is_big()), 0.9, func() -> void:
				needs.cheer(0.04)
				_act("sit" if warm else "happy", _rng.randf_range(4.0, 8.0), Callable())
				show_text_emote("ahh" if warm else "~", 1.6, Color(1, 0.9, 0.7) if warm else Color(0.75, 0.9, 1.0))
				if mind.discover("warmth", "basks by the warm greenhouse" if warm else "cools off by the ice pool"):
					say_once(("%s settles in the warmth by the greenhouse, blissful." if warm else "%s flops down by the cool ice pool. It likes things chilly.") % creature_name))
		"play":
			var ball: Node3D = home.free_ball()
			if ball and ball.global_position.distance_to(global_position) < 16.0:
				_chase = ball
				_set_state("chase")
			else:
				_act("play", 2.5, Callable())
				voice("playful", -3.0)
		_:
			_act("idle", _rng.randf_range(2.0, 4.0), Callable())


func _do_prank(prank: String) -> bool:
	match prank:
		"steal_veg":
			var plot: Node3D = home.ripe_plot(global_position)
			if plot == null:
				return false
			stats["pranks"] += 1
			_go(plot.global_position, 1.25, func() -> void:
				var veg: String = plot.steal()
				if veg == "":
					return
				_eat_item({"kind": "veg", "veg": veg}, false)
				sfx("harvest_pop", -4.0)
				say_once("%s helped itself to a %s from the garden!" % [creature_name, veg]), 0.6 + radius() + 0.8)
			return true
		"knock_over":
			var k: Node3D = home.random_knockable(global_position, 14.0)
			if k == null:
				return false
			stats["pranks"] += 1
			_go(k.global_position, 1.3, func() -> void:
				if not is_instance_valid(k):
					return
				var dir := (k.global_position - global_position)
				dir.y = 0
				k.knock(dir.normalized(), 1.0 + growth * 2.5)
				voice("playful")
				_act("play", 1.5, Callable())
				say_once("Crash! %s knocked over the %s." % [creature_name, k.display_name]), radius() + 0.35)
			return true
		"odd_nap":
			if needs.rest > 0.7:
				return false
			stats["pranks"] += 1
			var spot: Vector3 = home.odd_nap_spot(_rng)
			_go(spot, 0.9, func() -> void:
				_sleep(false)
				say_once("%s fell asleep %s." % [creature_name, home.describe_spot(global_position)]))
			return true
		"whine":
			stats["pranks"] += 1
			_whine("happy")
			return true
		"zoomies":
			if needs.rest < 0.35:
				return false
			stats["pranks"] += 1
			_start_zoomies()
			return true
		"steal_tool":
			var tool: Pickup = home.loose_item(global_position, 16.0, ["bucket", "brush", "scoop"], false)
			if tool == null:
				return false
			stats["pranks"] += 1
			_go(tool.global_position, 1.3, func() -> void:
				if not is_instance_valid(tool) or tool.is_queued_for_deletion():
					return
				var it: Dictionary = tool.item.duplicate(true)
				tool.queue_free()
				set_carry(it)
				voice("playful")
				_go(nav.random_point(_rng, global_position, 9.0, is_big()), 1.6, func() -> void:
					var where: String = home.describe_spot(global_position)
					_drop_carry()
					_act("play", 1.5, Callable())
					say_once("%s ran off with the %s and dropped it %s!" % [creature_name, Items.label(it), where])), radius() + 0.5)
			return true
		"dig":
			var plot: GardenPlot = home.growing_plot(global_position)
			if plot == null:
				return false
			stats["pranks"] += 1
			var dig_done := func() -> void:
				if plot.dig_up(0.2 + 0.4 * growth):
					sfx("dig", -2.0, lerpf(1.2, 0.7, growth))
					say_once("%s dug up the %s bed! %s" % [creature_name, plot.kind, "Soil everywhere." if is_big() else "The seedlings will need time to recover."])
			_go(plot.global_position, 1.2, func() -> void: _act("play", 2.4, dig_done, true), 0.4 + radius() + 0.6)
			return true
		"hide_food":
			if not home.bowl.has_food():
				return false
			stats["pranks"] += 1
			_go(home.bowl.approach_point(global_position), 1.2, func() -> void:
				if not home.bowl.has_food():
					return
				set_carry(home.bowl.take_food())
				voice("playful", -3.0)
				_go(home.odd_nap_spot(_rng), 1.3, func() -> void:
					var where: String = home.describe_spot(global_position)
					var it: Dictionary = carrying
					_drop_carry()
					_act("sit", 1.5, Callable())
					say_once("%s carried its %s off and hid it %s. Saving it for later?" % [creature_name, Items.label(it), where])), 0.5 + radius() * 0.6)
			return true
		"block_path":
			stats["pranks"] += 1
			_go(home.path_block_spot(_rng), 1.0, func() -> void:
				_act("sit", _rng.randf_range(12.0, 22.0), Callable())
				model.pose = "sleep"
				say_once(("%s flopped down right across the path. Good luck getting past!" if is_big() else "%s lies down in the middle of the path, watching you.") % creature_name))
			return true
	return false


## Weather and temperature preference: warmth lovers shiver and head for
## the greenhouse in rain or frost; cool lovers pant in the sun.
func _comfort_check() -> bool:
	var cold := weather in ["frost", "rain"]
	var hot := weather == "sun"
	if mind.likes_warm() and cold and _rng.randf() < 0.3:
		show_text_emote("brrr", 1.8, Color(0.75, 0.88, 1.0))
		voice("sad", -5.0)
		_go(nav.random_point(_rng, home.comfort_spot(true), 1.2, is_big()), 1.15, func() -> void:
			needs.cheer(0.05)
			_act("sit", _rng.randf_range(5.0, 9.0), Callable()))
		if mind.discover("warmth", "shivers in the cold and seeks the warm greenhouse"):
			say_once("%s shivers and trots off towards the warm greenhouse. It hates the cold." % creature_name)
		return true
	if mind.likes_cool() and hot and _rng.randf() < 0.3:
		show_text_emote("hah hah", 1.8, Color(1.0, 0.85, 0.6))
		_go(nav.random_point(_rng, home.comfort_spot(false), 1.2, is_big()), 1.1, func() -> void:
			needs.cheer(0.05)
			_act("happy", _rng.randf_range(4.0, 7.0), Callable()))
		if mind.discover("warmth", "pants in the sun and cools off by the ice pool"):
			say_once("%s pants in the sunshine and heads for the cool ice pool." % creature_name)
		return true
	if mind.likes_cool() and weather == "frost" and _rng.randf() < 0.15:
		needs.cheer(0.06)
		voice("playful", -3.0)
		_act("play", 2.5, Callable())
		if mind.discover("warmth", "frolics in the frost"):
			say_once("%s frolics in the frost, perfectly happy in the cold." % creature_name)
		return true
	return false


## Well-trained creatures lend a paw: tools lying about go back to their
## spot, dropped food goes into the bowl or the pantry.
func _help_check() -> bool:
	var m := mind.manners()
	if m < 0.55 or _rng.randf() > 0.3 * m or needs.rest < 0.3:
		return false
	var food: Pickup = null
	if needs.hunger > 0.5:
		food = home.loose_item(global_position, 14.0, ["food"], false)
	var tool: Pickup = home.loose_item(global_position, 14.0, ["bucket", "brush", "scoop"], true)
	var target: Pickup = food if food else tool
	if target == null:
		return false
	_go(target.global_position, 1.1, func() -> void:
		if not is_instance_valid(target) or target.is_queued_for_deletion():
			return
		var it: Dictionary = target.item.duplicate(true)
		target.queue_free()
		set_carry(it)
		var dest: Vector3 = home.bowl.approach_point(global_position) if Items.is_food(it) else Vector3(it.get("home", L.TOOL_RACK))
		_go(dest, 1.0, func() -> void:
			if carrying.is_empty():
				return
			var where: String = home.deliver(carrying, global_position)
			set_carry({})
			stats["helped"] = int(stats.get("helped", 0)) + 1
			needs.cheer(0.04)
			show_emote("sparkle", 1.4)
			voice("happy", -4.0)
			mind.discover("helpful", "tidies up after the keepers")
			say_once("%s carried the %s %s. What a helper!" % [creature_name, Items.label(it), where]), radius() + 0.9), radius() + 0.5)
	return true


## Playground toys (built with the playground upgrade): a safe outlet for
## energy that the creature uses on its own.
func _use_toy(toy: Dictionary) -> void:
	var p: Vector3 = toy["pos"]
	var kind: String = toy["kind"]
	_go(nav.random_point(_rng, p, 0.6, is_big()), 1.2, func() -> void:
		_face(p)
		needs.cheer(0.1)
		needs.rest = maxf(0.0, needs.rest - 0.02)
		stats["toy_plays"] = int(stats.get("toy_plays", 0)) + 1
		match kind:
			"post":
				sfx("toy_post", -4.0)
				_act("play", 3.0, Callable())
			"tunnel":
				sfx("toy_tunnel", -4.0)
				_start_zoomies()
				_dur = 3.0
			_:
				sfx("toy_swing", -4.0)
				_act("happy", 4.0, Callable())
		voice("playful", -3.0)
		show_emote("note", 1.4)
		if mind.discover("independent", "keeps itself busy at the playground"):
			say_once("%s found the %s and is having the time of its life." % [creature_name, {"post": "scratching post", "tunnel": "tunnel", "swing": "swing"}.get(kind, "toy")]), radius() + 0.4)


func _fake_sleep() -> void:
	_path.clear()
	_set_state("fakesleep")
	_dur = _rng.randf_range(4.0, 7.0)
	show_text_emote("z z… ?", 2.0, Color(0.8, 0.88, 1.0))
	if mind.discover("sleepy", "pretends to be asleep when called"):
		say_once("%s is suddenly, very convincingly, asleep. One eye is open." % creature_name)
	else:
		say_once("%s is pretending to sleep again." % creature_name)


## Holds an item in its mouth (mirrored to the other gardener).
func set_carry(it: Dictionary) -> void:
	carrying = it.duplicate(true)
	if _carry_visual and is_instance_valid(_carry_visual):
		_carry_visual.queue_free()
	_carry_visual = null
	if not it.is_empty() and model and model.mouth:
		_carry_visual = Items.make_visual(it)
		_carry_visual.scale = Vector3.ONE * clampf(0.8 / maxf(height(), 0.3), 0.15, 2.5)
		_carry_visual.position = Vector3(0, -0.12, 0.08)
		model.mouth.add_child(_carry_visual)
	NetSync.fx(self, "set_carry", [carrying])


func _drop_carry() -> void:
	if carrying.is_empty():
		return
	Pickup.spawn(home.items_root(), carrying, global_position + transform.basis.z * (radius() + 0.4) + Vector3(0, 0.4, 0), resolver, Vector3(carrying.get("home", global_position)) if carrying.has("home") else Vector3.INF)
	set_carry({})


func _start_zoomies() -> void:
	_set_state("zoomies")
	_dur = _rng.randf_range(4.0, 7.0)
	_speed_mul = 2.3
	_path = nav.find_path(global_position, nav.random_point(_rng, global_position, 6.0, is_big()), is_big())
	voice("playful")
	say_once("%s has the zoomies!" % creature_name)


func _whine(need: String) -> void:
	var p := _nearest_player()
	var kind := "hungry" if need == "hunger" else "sad"
	var icon: String = {"hunger": "hunger", "thirst": "thirst", "happy": "sad"}.get(need, "cloud")
	if p == null or p.global_position.distance_to(global_position) > 18.0:
		_act("sad", 3.0, Callable())
		show_emote(icon, 3.0)
		voice(kind, -2.0)
		return
	_go(p.global_position, 1.1, func() -> void:
		_face(p.global_position)
		_act("sad", 3.0, Callable())
		show_emote(icon, 3.0)
		voice(kind)
		var msg := {"hunger": "%s whines and looks at you. Its bowl is empty.", "thirst": "%s is thirsty and the trough is dry.", "happy": "%s wants some attention."}
		say_once(msg.get(need, "%s whines.") % creature_name), radius() + 1.2)


func _think_chase(_delta: float) -> void:
	model.pose = "idle"
	_speed_mul = 1.9
	if _chase == null or not is_instance_valid(_chase) or not _chase.is_inside_tree() or _t > 20.0:
		_chase = null
		_set_state("idle")
		return
	var d := _chase.global_position.distance_to(global_position)
	if d < radius() + 0.5:
		if _chase is RigidBody3D:
			var dir := (_chase.global_position - global_position)
			dir.y = 0
			var p := _nearest_player()
			if p and _rng.randf() < 0.35 + mind.skill("come") * 0.5:
				dir = p.global_position - _chase.global_position
				dir.y = 0
			(_chase as RigidBody3D).apply_central_impulse(dir.normalized() * (2.4 + growth * 3.0) + Vector3(0, 1.6, 0))
			sfx("ball_bounce", -4.0)
		needs.cheer(0.08)
		needs.rest = maxf(0.0, needs.rest - 0.01)
		voice("playful", -3.0)
		_chase = null
		_path.clear()
		_act("play", 1.6, Callable(), true)
		return
	_repath_t -= _delta
	if _repath_t <= 0.0 or _path.is_empty():
		_repath_t = 0.5
		_path = nav.find_path(global_position, _chase.global_position, is_big())
		_arrive_dist = 0.3
		if _path.is_empty():
			_chase = null
			_set_state("idle")


func _watch_players() -> void:
	var p := _nearest_player()
	if p and p.global_position.distance_to(global_position) < 6.0:
		var to := p.global_position - global_position
		model.look_yaw = wrapf(atan2(to.x, to.z) - _yaw, -PI, PI)
	else:
		model.look_yaw = 0.0


## A gardener holding food nearby: a well-trained creature sits and waits,
## an untrained one snatches it.
func _check_snatch_or_wait() -> void:
	if _snatch_cool > 0.0 or scripted:
		return
	for p in _players():
		if not p.has_method("clear_held"):
			continue
		var held: Dictionary = p.held
		if held.is_empty() or not Items.is_food(held):
			continue
		var d: float = p.global_position.distance_to(global_position)
		if d > radius() + 2.4:
			continue
		_snatch_cool = 6.0
		if state == "beg" or mind.roll(mind.obey_chance("wait", needs.trust, needs.happy) + 0.1):
			if state != "beg":
				_path.clear()
				_face(p.global_position)
				_set_state("beg")
				_dur = 10.0
				show_emote("hunger", 2.0)
				mind.reinforce("wait", Balance.ROUTINE_GAIN)
			return
		# snatch!
		stats["snatches"] += 1
		var it: Dictionary = held.duplicate()
		p.clear_held()
		_face(p.global_position)
		_eat_item(it, false)
		say_once("%s snatched the %s right out of your hands! (Teach it to wait.)" % [creature_name, Items.label(it)])
		return


# --- routines -----------------------------------------------------------------
func _eat_bowl() -> void:
	if not home.bowl.has_food():
		_whine("hunger")
		return
	_face(home.bowl.global_position)
	var it: Dictionary = home.bowl.take_food()
	stats["bowl_meals"] += 1
	mind.reinforce("bowl", Balance.ROUTINE_GAIN * 2.0)
	_eat_item(it, true)


func _eat_item(it: Dictionary, from_bowl: bool) -> void:
	var v := Items.food_value(it)
	var was_hungry := needs.hunger < 0.5
	if Items.food_contains(it, disliked) and not Items.food_contains(it, favourite) and mind.facet("picky") > 0.45:
		v *= 0.5
		show_text_emote("bleh", 1.6, Color(0.75, 0.9, 0.6))
		express("disgust", 1.8)
		voice("sad", -5.0)
		if mind.discover("picky", "turns its nose up at %s" % disliked):
			say_once("%s pulls a face at the %s and only nibbles. Not a favourite, then." % [creature_name, disliked])
	elif was_hungry and mind.facet("appetite") > 0.68 and mind.discover("appetite", "wolfs down every meal"):
		say_once("%s wolfs it down and looks around for seconds. What an appetite!" % creature_name)
	elif mind.facet("appetite") < 0.32 and mind.discover("appetite", "a dainty nibbler"):
		say_once("%s nibbles daintily and leaves crumbs. A small appetite." % creature_name)
	needs.hunger = minf(1.0, needs.hunger + v)
	needs.cheer(0.06)
	needs.trust = minf(1.0, needs.trust + 0.015)  # being fed builds a little trust
	if Items.food_contains(it, favourite):
		needs.cheer(Balance.FAVOURITE_BONUS_HAPPY)
		show_emote("heart", 2.0)
		say_once("%s loves %s! That's its favourite." % [creature_name, favourite])
		mind.discover("favourite", "adores %s" % favourite)
	if _digest < 0.0:
		_digest = Balance.DIGEST_SECONDS * _rng.randf_range(0.8, 1.2)
	_path.clear()
	_act("eat", 3.2, func() -> void:
		if from_bowl:
			sfx("bowl_clink", -6.0)
		voice("happy", -4.0), true)
	sfx("munch", 0.0, lerpf(1.2, 0.75, growth))


func _drink_trough() -> void:
	if not home.trough.has_water():
		_whine("thirst")
		return
	_face(home.trough.global_position)
	needs.thirst = minf(1.0, needs.thirst + home.trough.drink(0.25 + growth * 0.15) * 2.2)
	sfx("slurp", 0.0, lerpf(1.2, 0.75, growth))
	_act("eat", 2.6, Callable(), true)


func _go_to_bed(commanded: bool) -> void:
	var bed_ok: bool = home.bedding_clean() > 0.3
	var willing := commanded or mind.roll(0.3 + 0.7 * mind.skill("bed") + 0.12 * Economy.lvl("sleeping"))
	if not bed_ok and not commanded and _rng.randf() < 0.6:
		say_once("%s sniffs the dirty bedding and naps elsewhere. Fresh straw would help." % creature_name)
		willing = false
	if willing:
		_go(home.bed_point(), 1.0, func() -> void:
			_in_bed = true
			if commanded:
				_open_reward("bed")
			mind.reinforce("bed", Balance.ROUTINE_GAIN)
			if needs.rest < 0.85:
				_sleep(true)
			else:
				_act("sit", 10.0, Callable()), 0.6)
	else:
		_go(home.odd_nap_spot(_rng), 0.9, func() -> void:
			_sleep(false)
			say_once("%s curled up %s instead of in bed." % [creature_name, home.describe_spot(global_position)]))


func _sleep(in_bed: bool) -> void:
	_in_bed = in_bed
	_path.clear()
	_set_state("sleep")
	voice("sleepy", -6.0)


func _wake() -> void:
	if _in_bed:
		home.soil_bedding(0.12 + growth * 0.08)
	_in_bed = false
	_set_state("idle")
	_act("happy" if needs.happy > 0.5 else "idle", 1.5, Callable())


func _go_potty() -> void:
	_digest = -1.0
	_potty_due = false
	var trained := mind.roll(0.15 + 0.85 * mind.skill("toilet"))
	if trained:
		_go(home.potty_point(_rng), 1.1, func() -> void:
			mind.reinforce("toilet", Balance.ROUTINE_GAIN * 2.0)
			_act("sit", 2.2, func() -> void:
				home.add_dropping(global_position, growth, true)
				say_once("Good %s! It used the potty patch." % creature_name)), 0.4)
	else:
		stats["potty_misses"] += 1
		_act("sit", 2.0, func() -> void:
			home.add_dropping(global_position - transform.basis.z * radius() * 0.8, growth, false)
			say_once("Oops… %s left a little present %s." % [creature_name, home.describe_spot(global_position)]))


func _open_reward(skill: String) -> void:
	_reward = {"skill": skill, "until": _clock + Balance.REWARD_WINDOW}


func _reward_check(_rewarded: bool) -> void:
	if _reward.is_empty():
		return
	mind.reinforce(_reward["skill"], Balance.TRAIN_REWARDED)
	stats["rewarded"] += 1
	show_emote("sparkle", 1.6)
	sfx("learned", -8.0)
	say_once("%s learned something! (%s)" % [creature_name, CreatureMind.SKILL_LABELS.get(_reward["skill"], _reward["skill"])])
	_reward = {}


# --- state helpers ------------------------------------------------------------
func _set_state(s: String) -> void:
	state = s
	_t = 0.0
	_dur = 0.0
	if s != "walk" and s != "chase" and s != "zoomies":
		_speed_mul = 1.0
	if s == "idle":
		_decide_in = _rng.randf_range(1.5, 4.0)
		_follow = null
	model.pose = {"sleep": "sleep", "sit": "sit", "stay": "sit", "eat": "eat", "happy": "happy", "sad": "sad", "groom": "groom", "play": "play", "beg": "beg"}.get(s, "idle")


func _act(pose: String, seconds: float, done: Callable, interrupt := false) -> void:
	if interrupt:
		_path.clear()
	_set_state(pose)
	_dur = seconds
	_on_done = done


func _go(p: Vector3, speed: float, arrive: Callable, arrive_dist := 0.5) -> void:
	_path = nav.find_path(global_position, p, is_big())
	_goal = p
	_speed_mul = speed
	_arrive_dist = arrive_dist
	_on_arrive = arrive
	_set_state("walk")
	_speed_mul = speed
	if _path.is_empty():
		_arrived()


func _arrived() -> void:
	var cb := _on_arrive
	_on_arrive = Callable()
	_follow = null
	if state == "walk":
		_set_state("idle")
	if cb.is_valid():
		cb.call()


func _face(p: Vector3) -> void:
	var to := p - global_position
	if Vector2(to.x, to.z).length() > 0.05:
		_yaw = atan2(to.x, to.z)
		rotation.y = _yaw


func _players() -> Array:
	return home.players if home else []


func _nearest_player() -> Node3D:
	var best: Node3D = null
	var bd := INF
	for p in _players():
		var d: float = p.global_position.distance_to(global_position)
		if d < bd:
			bd = d
			best = p
	return best


var _said := {}
## Contextual remarks, throttled so the same line never spams.
func say_once(text: String, cooldown := 25.0) -> void:
	var key := text.substr(0, 24)
	if _said.has(key) and _clock - float(_said[key]) < cooldown:
		return
	_said[key] = _clock
	said.emit(text)


# --- interact key on the creature ---------------------------------------------
func _action_for(player: Node) -> String:
	if scripted:
		return ""
	var held: Dictionary = player.held
	if not held.is_empty():
		if Items.is_food(held):
			return "Give %s to %s" % [Items.label(held), creature_name]
		match held.get("kind", ""):
			"brush":
				return "Brush %s" % creature_name
			"bucket":
				if int(held.get("water", 0)) > 0:
					return "Wash %s" % creature_name
		return ""
	return "Pet %s" % creature_name


func _use_by(player: Node) -> void:
	var held: Dictionary = player.held
	if held.is_empty():
		pet(player)
		if player.has_method("play_action"):
			player.play_action("pet", 1.0)
		return
	if Items.is_food(held):
		var it := held.duplicate()
		player.clear_held()
		feed_by_hand(player, it)
		return
	match held.get("kind", ""):
		"brush":
			player.play_action("work", 1.2)
			groom(player, "brush")
		"bucket":
			if int(held.get("water", 0)) > 0:
				player.play_action("work", 1.0)
				var nh := held.duplicate()
				nh["water"] = int(held.get("water", 0)) - 1
				player.set_held(nh)
				groom(player, "wash")


# --- scripted control (hatching, farewell) ------------------------------------
func script_walk_to(p: Vector3, speed := 1.0) -> void:
	_path = PackedVector3Array([p])
	_arrive_dist = 0.2
	_speed_mul = speed
	_on_arrive = Callable()


func script_pose(pose: String) -> void:
	model.pose = pose


func is_walking() -> bool:
	return not _path.is_empty()


## Snapshot for the HUD, the dev panel and the upbringing score.
func summary() -> Dictionary:
	return {
		"name": creature_name, "species": species_id, "trait": mind.trait_name,
		"stage": stage(), "stage_name": stage_name(), "growth": growth,
		"needs": needs.to_dict(), "manners": mind.manners(), "favourite": favourite,
		"seed": creature_seed, "height": height(), "age": needs.tracked_time,
		"quirks": mind.discovered.values(), "events": notable_events(), "genes": genes.duplicate(true),
	}


## A few memorable facts for the scrapbook.
func notable_events() -> Array[String]:
	var out: Array[String] = []
	var pr := int(stats.get("pranks", 0))
	if pr >= 8:
		out.append("Pulled %d pranks. A true rascal." % pr)
	elif pr >= 2:
		out.append("Got up to mischief %d times." % pr)
	elif pr == 0:
		out.append("Never once misbehaved.")
	var helped := int(stats.get("helped", 0))
	if helped > 0:
		out.append("Helped tidy up %d time%s." % [helped, "" if helped == 1 else "s"])
	var sn := int(stats.get("snatches", 0))
	if sn > 0:
		out.append("Snatched food from a keeper's hands %d time%s." % [sn, "" if sn == 1 else "s"])
	var toys := int(stats.get("toy_plays", 0))
	if toys > 0:
		out.append("Played at the playground %d time%s." % [toys, "" if toys == 1 else "s"])
	var best := ""
	for sk in CreatureMind.SKILLS:
		if mind.skill(sk) >= 0.75 and (best == "" or mind.skill(sk) > mind.skill(best)):
			best = sk
	if best != "":
		out.append("Learned: %s." % CreatureMind.SKILL_LABELS.get(best, best).to_lower())
	return out


## Tears in the balloon basket (mirrored to the other gardener).
func set_crying(on: bool) -> void:
	model.cry(on)
	NetSync.fx(self, "set_crying", [on])


# --- network mirror -------------------------------------------------------------
var _net_last_pos := Vector3.ZERO
var _net_move := 0.0


func net_state() -> Dictionary:
	var nd := {}
	for n in CreatureNeeds.NAMES:
		nd[n] = Net.q(needs.get_need(n), 0.02)
	var sk := {}
	for s in CreatureMind.SKILLS:
		sk[s] = Net.q(mind.skill(s), 0.02)
	return {"st": state, "po": model.pose, "g": Net.q(growth, 0.002), "nd": nd, "sk": sk, "sc": scripted, "gr": grounded, "nm": creature_name}


func net_apply(d: Dictionary) -> void:
	state = str(d.get("st", state))
	model.pose = str(d.get("po", model.pose))
	scripted = bool(d.get("sc", scripted))
	grounded = bool(d.get("gr", grounded))
	creature_name = str(d.get("nm", creature_name))
	var nd: Dictionary = d.get("nd", {})
	for n: String in nd:
		needs.set_need(n, float(nd[n]))
	var sk: Dictionary = d.get("sk", {})
	for s: String in sk:
		mind.set_skill(s, float(sk[s]))
	var g := float(d.get("g", growth))
	if absf(g - growth) > 0.0005:
		growth = g
		_apply_size(false)
		_stage = stage()  # the host announces stage changes itself


## Guest: animate from the mirrored position and pose; no decisions here.
func _puppet_process(delta: float) -> void:
	_clock += delta
	var moved := global_position - _net_last_pos
	moved.y = 0.0
	_net_last_pos = global_position
	var base_speed := 1.15 * float(Species.info(species_id).get("speed", 1.0)) * (0.75 + 0.5 * sqrt(height()))
	var spd := moved.length() / maxf(delta, 0.001)
	_net_move = lerpf(_net_move, clampf(spd / (base_speed * 1.2), 0.0, 1.0) if spd > 0.05 else 0.0, clampf(delta * 8.0, 0.0, 1.0))
	var footfall := model.animate(delta, _net_move if _net_move > 0.05 else 0.0)
	model.mood = clampf((needs.happy - 0.45) * 2.2, -1.0, 1.0)
	if footfall:
		_footstep()
	_update_emote(delta)


# --- save ---------------------------------------------------------------------------
func save_state() -> Dictionary:
	return {
		"species": species_id, "name": creature_name, "trait": mind.trait_name, "seed": creature_seed,
		"growth": growth, "needs": needs.to_save(), "skills": mind.skills.duplicate(), "stats": stats.duplicate(),
		"favourite": favourite, "pos": global_position, "disc": mind.discovered.duplicate(), "carry": carrying.duplicate(true),
		"genes": genes.duplicate(true),
	}


func load_state(d: Dictionary) -> void:
	growth = clampf(float(d.get("growth", growth)), 0.0, 1.0)
	needs.from_save(d.get("needs", {}))
	var sk: Dictionary = d.get("skills", {})
	for s: String in sk:
		mind.set_skill(s, float(sk[s]))
	var st: Dictionary = d.get("stats", {})
	for k: String in st:
		stats[k] = st[k]
	favourite = str(d.get("favourite", favourite))
	var disc: Dictionary = d.get("disc", {})
	mind.discovered = disc.duplicate()
	var carry: Dictionary = d.get("carry", {})
	if not carry.is_empty() and home:
		home.deliver.call_deferred(carry, global_position)
	_apply_size(true)
	_stage = stage()
