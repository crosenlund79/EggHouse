class_name Companion
extends Node3D
## The homestead creature on an outing. The real creature stays safely
## paused at home (needs, growth and training frozen); this is its travel
## double, built from the same species, seed and look. It trots after the
## nearest gardener, sniffs about, and can be introduced to wild friends.
## Host-driven; the guest mirrors position and pose.

var info := {}               # {sp, nm, sd, h, tr, genes}
var model: CreatureModel
var height := 1.0
var puppet := false
var resolver: AssetResolver
var busy_t := 0.0            # playing with a new friend
var _yaw := 0.0
var _t := 0.0
var _sniff := 0.0
var _label: Label3D
var _emote: Sprite3D
var _emote_t := 0.0
var _voice: AudioStreamPlayer3D
var _last := Vector3.ZERO
var _move := 0.0
var _goal := Vector3.INF


func setup(d: Dictionary, res: AssetResolver) -> void:
	info = d
	resolver = res
	name = "Companion"
	set_meta("net_dynamic", true)
	model = CreatureModel.new()
	model.build(str(d.get("sp", "fluffle")), int(d.get("sd", 1)), d.get("genes", {}))
	# very large adults travel a little more compactly
	height = clampf(float(d.get("h", 1.0)), 0.5, 2.2)
	model.scale = Vector3.ONE * height
	model.size = height
	add_child(model)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 30
	_label.outline_size = 10
	_label.pixel_size = 0.005
	_label.text = str(d.get("nm", ""))
	_label.position = Vector3(0, height * 1.1 + 0.2, 0)
	_label.modulate = Color(1, 0.96, 0.8)
	_label.outline_modulate = Color(0.3, 0.2, 0.15)
	add_child(_label)
	_emote = Sprite3D.new()
	_emote.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_emote.no_depth_test = true
	_emote.pixel_size = 0.0045
	_emote.visible = false
	_emote.position = Vector3(0, height * 1.1 + 0.55, 0)
	add_child(_emote)
	_voice = AudioStreamPlayer3D.new()
	_voice.unit_size = 7.0
	add_child(_voice)


func creature_name() -> String:
	return str(info.get("nm", "your creature"))


func _ready() -> void:
	_last = global_position


func walk_to(p: Vector3, seconds: float) -> void:
	_goal = p
	busy_t = seconds


func _process(delta: float) -> void:
	_t += delta
	if _emote_t > 0.0:
		_emote_t -= delta
		if _emote_t <= 0.0:
			_emote.visible = false
	if puppet:
		var mv := global_position - _last
		mv.y = 0.0
		_last = global_position
		var spd := mv.length() / maxf(delta, 0.001)
		_move = lerpf(_move, 1.0 if spd > 0.15 else 0.0, clampf(delta * 8.0, 0.0, 1.0))
		if spd > 0.15:
			_yaw = lerp_angle(_yaw, atan2(mv.x, mv.z), clampf(delta * 8.0, 0.0, 1.0))
		model.rotation.y = _yaw
		model.animate(delta, _move)
		return
	var terrain := DestTerrain.current
	if terrain == null:
		return
	var walk := 0.0
	var target := Vector3.INF
	if busy_t > 0.0:
		busy_t -= delta
		target = _goal
		if busy_t <= 0.0:
			_goal = Vector3.INF
	else:
		var lead: Node3D = null
		var best := 1e9
		for p in get_tree().get_nodes_in_group("gardeners"):
			var d := (p as Node3D).global_position.distance_to(global_position)
			if d < best:
				best = d
				lead = p
		if lead and best > 2.2 + height * 0.5:
			var back := lead.global_position - global_position
			back.y = 0.0
			target = lead.global_position - back.normalized() * (1.6 + height * 0.4)
		elif lead:
			_sniff -= delta
			if _sniff <= 0.0:
				_sniff = randf_range(5.0, 11.0)
				model.pose = ["idle", "sit", "play", "eat"][randi() % 4]
	if target != Vector3.INF:
		var to := target - global_position
		to.y = 0.0
		if to.length() > 0.3:
			model.pose = "idle"
			var spd := 1.4 * (0.8 + 0.3 * height) * (1.6 if to.length() > 6.0 else 1.0)
			var nxt := global_position + to.normalized() * minf(spd * delta, to.length())
			if terrain.inside_margin(nxt.x, nxt.z) > 0.8:
				global_position = Vector3(nxt.x, terrain.height_at(nxt.x, nxt.z), nxt.z)
			_yaw = lerp_angle(_yaw, atan2(to.x, to.z), clampf(delta * 6.0, 0.0, 1.0))
			walk = 1.0
	# far behind (a gardener fell or ran ahead): catch up gently
	model.rotation.y = _yaw
	model.mood = 0.6
	model.animate(delta, walk)


func show_emote(icon: String, seconds := 2.0) -> void:
	_emote.texture = Icons.get_icon(icon)
	_emote.visible = true
	_emote_t = seconds
	NetSync.fx(self, "show_emote", [icon, seconds])


func celebrate() -> void:
	model.pose = "play"
	_sniff = 4.0
	show_emote("heart", 4.0)
	voice("happy")
	NetSync.fx(self, "celebrate")


func voice(kind: String) -> void:
	if resolver == null:
		return
	var s := resolver.get_audio(Species.voice_of(str(info.get("sp", "fluffle"))) + "_" + kind)
	if s:
		_voice.stream = s
		_voice.pitch_scale = lerpf(1.1, 0.75, clampf(height - 0.8, 0.0, 1.2))
		_voice.volume_db = -6.0
		_voice.play()


func net_puppet() -> void:
	puppet = true


func net_state() -> Dictionary:
	return {"po": model.pose}


func net_apply(d: Dictionary) -> void:
	model.pose = str(d.get("po", "idle"))
