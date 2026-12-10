class_name Npc
extends Node3D
## A villager met on an expedition: the gardener body with their own
## colours, hat and props, a name tag, a speech bubble and a few idle
## habits (looking at whoever comes close, waving hello). What they say is
## decided by the Expedition (quests first, then chatter and hints): there
## is no dialogue engine and no branching, just short, light lines.

signal talked(npc: Npc, by: Node)

const PEOPLE := {
	"fern": {
		"name": "Professor Fern", "role": "Botanist", "pitch": 1.15,
		"look": {"shirt": Color(0.45, 0.62, 0.4), "overalls": Color(0.72, 0.6, 0.42), "band": Color(0.95, 0.7, 0.4), "hair": Color(0.62, 0.3, 0.18), "skin": Color(0.88, 0.68, 0.52), "hat_style": "none"},
		"hat": "sunhat", "extras": ["glasses", "satchel"],
		"chatter": [
			"Did you know moss grows faster when you compliment it? Unproven. But I keep trying.",
			"Sunroots love warm soil. Glowberries prefer it shady. Moonbeans just want to be left alone.",
			"Those curly plants in the Hollow? Fiddle-spirals. Don't fiddle with them.",
			"Every seed you plant at home is a little expedition of its own.",
		],
	},
	"pemberton": {
		"name": "Dr. Pemberton", "role": "Creature researcher", "pitch": 0.85,
		"look": {"shirt": Color(0.92, 0.88, 0.8), "overalls": Color(0.55, 0.42, 0.3), "band": Color(0.75, 0.25, 0.25), "hair": Color(0.92, 0.92, 0.9), "skin": Color(0.96, 0.8, 0.7), "hat_style": "none"},
		"hat": "pith", "extras": ["moustache", "notebook", "bowtie"], "glasses_after": "pemberton_specs",
		"chatter": [
			"Wild creatures are shy at first. Visit them often and they will remember you.",
			"A happy, grown-up creature of yours might make friends with a wild one. Families have formed that way!",
			"Fluffles and Moomphs together? Fluffy moss! I have seen it with my own eyes. Well, blurry eyes.",
			"Timid creatures warm up slowly. Mischievous ones warm up quickly, then steal your sandwich.",
			"Some keepers swear they've met their old creatures again out here, all grown up.",
		],
	},
	"morel": {
		"name": "Old Morel", "role": "Mushroom collector", "pitch": 0.78,
		"look": {"shirt": Color(0.55, 0.42, 0.65), "overalls": Color(0.42, 0.32, 0.48), "band": Color(0.9, 0.82, 0.5), "hair": Color(0.85, 0.85, 0.82), "skin": Color(0.94, 0.78, 0.66), "hat_style": "none"},
		"hat": "mushroom", "extras": ["beard", "basket"],
		"chatter": [
			"Never trust a mushroom that winks at you. Excellent soup, though.",
			"The glowing ones come out when nobody's looking. So look away. ...Now look back! Missed it.",
			"Moomphs love it here. Something about the damp. Same as me.",
			"Twilight eggs hum at night. I've heard one under my bed. I don't own a bed.",
		],
	},
	"opaline": {
		"name": "Opaline", "role": "Egg specialist", "pitch": 1.25,
		"look": {"shirt": Color(0.78, 0.72, 0.92), "overalls": Color(0.48, 0.42, 0.7), "band": Color(0.6, 0.9, 0.95), "hair": Color(0.96, 0.96, 1.0), "skin": Color(0.86, 0.72, 0.62), "hat_style": "none"},
		"hat": "hood", "extras": ["lantern"],
		"chatter": [
			"A Frostborn egg likes it cool. Keep it out of that cosy greenhouse of yours.",
			"Sunstone eggs want real warmth. Twilight eggs want company. Every egg is a little different.",
			"Never peek inside an egg. It spoils the surprise, and the egg finds it rude.",
			"Prismatic eggs are rarest of all. They shimmer when you walk around them.",
			"Stored eggs sleep peacefully on a shelf until you're ready. No rush, no harm.",
		],
	},
	"mabel": {
		"name": "Mabel", "role": "Merchant", "pitch": 1.1,
		"look": {"shirt": Color(0.98, 0.9, 0.8), "overalls": Color(0.86, 0.42, 0.38), "band": Color(0.98, 0.95, 0.88), "hair": Color(0.45, 0.28, 0.2), "skin": Color(0.98, 0.82, 0.7), "hat_style": "none"},
		"hat": "scarf", "extras": ["apron"],
		"chatter": [
			"Everything has a price, dear. Usually acorns. Sometimes pebbles. Once, a very nice hat.",
			"Lost belongings turn up everywhere. Curio pays well for them in kindness.",
			"Fresh spice bundles! Well. Fresh-ish.",
			"I hear the egg seller near your homestead takes requests these days.",
		],
	},
	"turnip": {
		"name": "Grandpa Turnip", "role": "Elderly gardener", "pitch": 0.7,
		"look": {"shirt": Color(0.86, 0.82, 0.72), "overalls": Color(0.38, 0.45, 0.5), "band": Color(0.6, 0.35, 0.25), "hair": Color(0.88, 0.88, 0.86), "skin": Color(0.92, 0.74, 0.6), "hat_style": "none"},
		"hat": "flatcap", "extras": ["beard", "cane"],
		"chatter": [
			"In my day we talked to our vegetables. Still do. They never interrupt.",
			"Water the curiosity bed and plant what you find. Odd seeds grow odd and lovely things.",
			"A creature that eats well grows well. A creature that eats a sunroot grows warm.",
			"Rain's good for the garden. Stay home on rainy days? Pah. Go exploring!",
		],
	},
	"curio": {
		"name": "Mr. Curio", "role": "Collector", "pitch": 0.95,
		"look": {"shirt": Color(0.95, 0.92, 0.85), "overalls": Color(0.36, 0.26, 0.45), "band": Color(0.85, 0.7, 0.3), "hair": Color(0.25, 0.2, 0.18), "skin": Color(0.9, 0.76, 0.64), "hat_style": "none"},
		"hat": "tophat", "extras": ["monocle", "bowtie"],
		"chatter": [
			"Artefacts tell stories. This egg cup, for instance, tells me somebody had enormous breakfasts.",
			"Display your finds at home. A collection is only half the fun if nobody sees it.",
			"The Crystal Caverns hold the oddest eggs. And the dampest socks.",
			"I collect everything except dust. Dust collects me.",
		],
	},
}

var npc_id := "fern"
var model: PlayerModel
var tag: Label3D
var bubble: Label3D
var _bubble_t := 0.0
var _wave_cool := 0.0
var _chat_i := 0
var _greeted := {}
var _glasses: Node3D
var _voice: AudioStreamPlayer3D
var resolver: AssetResolver


func setup(id: String, res: AssetResolver) -> void:
	npc_id = id
	resolver = res
	name = "Npc_" + id
	var p: Dictionary = PEOPLE[id]
	model = PlayerModel.new()
	add_child(model)
	model.build(0, p["look"])
	if id == "mabel":
		model.scale = Vector3(1.12, 0.98, 1.1)
	elif id == "curio":
		model.scale = Vector3(0.96, 1.08, 0.96)
	elif id == "turnip":
		model.scale = Vector3(1.0, 0.94, 1.0)
	_build_hat(str(p["hat"]))
	for e: String in p["extras"]:
		_build_extra(e)
	tag = Label3D.new()
	tag.text = "%s\n%s" % [p["name"], p["role"]]
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.font_size = 30
	tag.outline_size = 10
	tag.pixel_size = 0.005
	tag.modulate = Color(1, 0.97, 0.9)
	tag.outline_modulate = Color(0.25, 0.18, 0.15)
	tag.position = Vector3(0, 1.75, 0)
	add_child(tag)
	bubble = Label3D.new()
	bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bubble.no_depth_test = true
	bubble.font_size = 26
	bubble.outline_size = 9
	bubble.pixel_size = 0.0045
	bubble.width = 620.0
	bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bubble.modulate = Color(0.2, 0.15, 0.14)
	bubble.outline_modulate = Color(1, 0.98, 0.93)
	bubble.position = Vector3(0, 2.35, 0)
	bubble.render_priority = 6
	bubble.visible = false
	add_child(bubble)
	_voice = AudioStreamPlayer3D.new()
	_voice.unit_size = 6.0
	add_child(_voice)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.2
	cs.shape = cap
	cs.position.y = 0.6
	body.add_child(cs)
	add_child(body)


func display_name() -> String:
	return str(PEOPLE[npc_id]["name"])


func chatter_line() -> String:
	var lines: Array = PEOPLE[npc_id]["chatter"]
	_chat_i = (_chat_i + 1) % lines.size()
	return lines[_chat_i]


## Spoken line: speech bubble, a wave and a little burble of a voice.
func say(text: String, seconds := 6.0) -> void:
	bubble.text = text
	bubble.visible = true
	_bubble_t = seconds
	model.action = "wave"
	model.action_amount = 0.0
	_wave_cool = 1.2
	if resolver:
		var s := resolver.get_audio("npc_chatter")
		if s:
			_voice.stream = s
			_voice.pitch_scale = float(PEOPLE[npc_id]["pitch"]) * randf_range(0.95, 1.05)
			_voice.volume_db = -8.0
			_voice.play()
	NetSync.fx(self, "say", [text, seconds])


## Pemberton gets his spectacles back once they are returned.
func refresh(c: Collection) -> void:
	var q := str(PEOPLE[npc_id].get("glasses_after", ""))
	if q != "" and _glasses == null and Quests.status(c, q) == "done":
		_build_extra("glasses")


func _process(delta: float) -> void:
	var nearest: Node3D = null
	var best := 5.0
	for p in get_tree().get_nodes_in_group("gardeners"):
		var d: float = (p as Node3D).global_position.distance_to(global_position)
		if d < best:
			best = d
			nearest = p
			if not _greeted.has(p) and d < 3.5:
				_greeted[p] = true
				model.action = "wave"
				_wave_cool = 1.4
	if nearest:
		var to := nearest.global_position - global_position
		model.rotation.y = lerp_angle(model.rotation.y, atan2(to.x, to.z), clampf(delta * 3.0, 0.0, 1.0))
		model.look_at_point(nearest.global_position + Vector3(0, 0.9, 0), true)
	else:
		model.look_at_point(Vector3.ZERO, false)
	_wave_cool -= delta
	if _wave_cool <= 0.0 and model.action == "wave":
		model.action = ""
	model.animate(delta, 0.0, false, false, false)
	if _bubble_t > 0.0:
		_bubble_t -= delta
		if _bubble_t <= 0.0:
			bubble.visible = false
	tag.visible = best < 6.0 and not bubble.visible


# --- hats and props ------------------------------------------------------------------
func _part(parent: Node3D, k: MeshKit, glow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(Materials.emissive() if glow else Materials.world())
	parent.add_child(mi)
	return mi


func _build_hat(kind: String) -> void:
	var k := MeshKit.new()
	k.jitter = 0.015
	var xf := Transform3D(Basis(Vector3.RIGHT, -0.1), Vector3(0, 0.33, -0.01))
	var band: Color = model.band
	match kind:
		"sunhat":
			k.add_lathe(xf, [Vector2(0.48, -0.03), Vector2(0.47, 0.0), Vector2(0.3, 0.04), Vector2(0.2, 0.06), Vector2(0.19, 0.15), Vector2(0.0, 0.18)], 22, Color(0.95, 0.88, 0.7), Callable(), true, false)
			k.add_lathe(xf * Transform3D(Basis(), Vector3(0, 0.06, 0)), [Vector2(0.2, 0), Vector2(0.196, 0.05)], 18, Color(0.45, 0.62, 0.4), Callable(), false, false)
			for i in 4:
				var a := 0.4 + i * 0.35
				k.add_blob(xf * MeshKit.xf_at(Vector3(cos(a) * 0.2, 0.1, sin(a) * 0.2)), Vector3(0.045, 0.04, 0.045), [Color(0.98, 0.6, 0.7), Color(0.98, 0.9, 0.5), Color(0.7, 0.7, 1.0), Color(1, 1, 1)][i], 1, 0.2)
		"pith":
			k.add_lathe(xf, [Vector2(0.36, -0.02), Vector2(0.34, 0.02), Vector2(0.24, 0.06), Vector2(0.23, 0.16), Vector2(0.15, 0.24), Vector2(0.0, 0.26)], 18, Color(0.88, 0.82, 0.66), Callable(), true, false)
			k.add_lathe(xf * Transform3D(Basis(), Vector3(0, 0.06, 0)), [Vector2(0.235, 0), Vector2(0.232, 0.04)], 18, Color(0.55, 0.42, 0.3), Callable(), false, false)
		"mushroom":
			k.add_lathe(xf * Transform3D(Basis(), Vector3(0, -0.02, 0)), [Vector2(0.42, 0.0), Vector2(0.44, 0.06), Vector2(0.36, 0.2), Vector2(0.2, 0.32), Vector2(0.0, 0.36)], 20, Color(0.86, 0.22, 0.2), Callable(), true, false)
			for i in 7:
				var a := TAU * i / 7.0
				k.add_blob(xf * MeshKit.xf_at(Vector3(cos(a) * 0.3, 0.15 + (i % 2) * 0.08, sin(a) * 0.3)), Vector3(0.05, 0.025, 0.05), Color(1, 0.97, 0.9), 1, 0.1)
		"hood":
			k.add_blob(MeshKit.xf_at(Vector3(0, 0.25, -0.1)), Vector3(0.28, 0.28, 0.25), model.overalls, 2, 0.05, 2)
			k.add_torus(Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.15), Vector3(0, 0.22, 0.17)), 0.21, 0.04, model.overalls.lightened(0.1), 18, 5)
		"scarf":
			k.add_blob(MeshKit.xf_at(Vector3(0, 0.3, -0.03)), Vector3(0.25, 0.17, 0.24), Color(0.9, 0.36, 0.38), 2, 0.05, 0, 0.0, 0.0, func(n: Vector3, w: Vector3) -> Color:
				return Color(1, 0.95, 0.9) if fposmod(w.x * 22.0 + w.z * 22.0, 2.0) < 0.5 else Color(0.9, 0.36, 0.38))
			k.add_blob(MeshKit.xf_at(Vector3(0.12, 0.18, -0.2)), Vector3(0.07, 0.05, 0.05), Color(0.9, 0.36, 0.38), 1, 0.1)
		"flatcap":
			k.add_blob(xf * MeshKit.xf_at(Vector3(0, 0.03, -0.01)), Vector3(0.25, 0.09, 0.26), Color(0.5, 0.45, 0.38), 2, 0.04)
			k.add_blob(xf * MeshKit.xf_at(Vector3(0, -0.01, 0.2)), Vector3(0.18, 0.025, 0.1), Color(0.45, 0.4, 0.33), 1, 0.02)
		"tophat":
			k.add_cylinder(xf, 0.33, 0.33, 0.025, 18, Color(0.18, 0.16, 0.2))
			k.add_cylinder(xf * Transform3D(Basis(), Vector3(0, 0.02, 0)), 0.19, 0.21, 0.36, 16, Color(0.2, 0.18, 0.22))
			k.add_cylinder(xf * Transform3D(Basis(), Vector3(0, 0.04, 0)), 0.215, 0.215, 0.06, 16, band)
	_part(model.head, k)


func _build_extra(kind: String) -> void:
	var k := MeshKit.new()
	k.jitter = 0.01
	var parent: Node3D = model.head
	match kind:
		"glasses":
			for sx in [-1.0, 1.0]:
				k.add_torus(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(sx * 0.08, 0.21, 0.215)), 0.045, 0.008, Color(0.35, 0.25, 0.15), 14, 4)
			k.add_stick(Vector3(-0.035, 0.215, 0.22), Vector3(0.035, 0.215, 0.22), 0.006, 0.006, Color(0.35, 0.25, 0.15), 4)
		"monocle":
			k.add_torus(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.08, 0.21, 0.22)), 0.05, 0.008, Color(0.9, 0.75, 0.3), 14, 4)
			k.add_stick(Vector3(0.12, 0.18, 0.22), Vector3(0.16, 0.02, 0.18), 0.003, 0.003, Color(0.9, 0.75, 0.3), 3)
		"beard":
			k.add_blob(MeshKit.xf_at(Vector3(0, 0.06, 0.15)), Vector3(0.17, 0.16, 0.1), model.hair, 2, 0.12, 5)
			k.add_blob(MeshKit.xf_at(Vector3(0, -0.06, 0.17)), Vector3(0.1, 0.1, 0.07), model.hair, 1, 0.15, 6)
		"moustache":
			for sx in [-1.0, 1.0]:
				k.add_blob(MeshKit.xf_at(Vector3(sx * 0.055, 0.135, 0.215), 0.0, Vector3.ONE, Vector3(0, 0, sx * 0.35)), Vector3(0.06, 0.022, 0.025), model.hair, 1, 0.1)
		"bowtie":
			parent = model.torso
			for sx in [-1.0, 1.0]:
				k.add_blob(MeshKit.xf_at(Vector3(sx * 0.045, 0.42, 0.12)), Vector3(0.045, 0.03, 0.02), model.band, 1, 0.0)
		"apron":
			parent = model.torso
			k.add_box(MeshKit.xf_at(Vector3(0, 0.08, 0.2), 0.0, Vector3.ONE, Vector3(-0.08, 0, 0)), Vector3(0.3, 0.32, 0.02), Color(0.98, 0.96, 0.9), 0.02)
			k.add_box(MeshKit.xf_at(Vector3(0, 0.06, 0.215)), Vector3(0.14, 0.08, 0.02), Color(0.95, 0.75, 0.7), 0.01)
		"satchel":
			parent = model.torso
			k.add_box(MeshKit.xf_at(Vector3(-0.22, 0.02, 0.05)), Vector3(0.08, 0.18, 0.2), Color(0.55, 0.38, 0.24), 0.03)
			k.add_stick(Vector3(-0.2, 0.08, 0.05), Vector3(0.16, 0.42, 0.06), 0.012, 0.012, Color(0.45, 0.3, 0.2), 4)
		"notebook":
			parent = model.arm_l
			k.add_box(MeshKit.xf_at(Vector3(-0.06, -0.3, 0.06), 0.3), Vector3(0.14, 0.18, 0.03), Color(0.65, 0.3, 0.25), 0.01)
		"basket":
			parent = model.arm_l
			k.add_lathe(MeshKit.xf_at(Vector3(-0.08, -0.42, 0.05)), [Vector2(0.1, 0.0), Vector2(0.14, 0.12)], 10, Color(0.75, 0.56, 0.32), Callable(), true, false)
			k.add_torus(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.08, -0.3, 0.05)), 0.12, 0.012, Color(0.6, 0.42, 0.24), 10, 3, PI)
			for i in 3:
				k.add_blob(MeshKit.xf_at(Vector3(-0.12 + i * 0.04, -0.29, 0.05)), Vector3(0.04, 0.03, 0.04), [Color(0.86, 0.22, 0.2), Color(0.98, 0.75, 0.35), Color(0.6, 0.45, 0.85)][i], 1, 0.1)
		"cane":
			parent = model.arm_r
			k.add_stick(Vector3(0.05, -0.3, 0.04), Vector3(0.08, -0.85, 0.12), 0.018, 0.016, Color(0.45, 0.3, 0.2), 5)
			k.add_torus(Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0.05, -0.27, 0.04)), 0.04, 0.015, Color(0.45, 0.3, 0.2), 8, 4, PI)
		"lantern":
			parent = model.arm_l
			k.add_stick(Vector3(-0.05, -0.3, 0.05), Vector3(-0.05, -0.38, 0.05), 0.008, 0.008, Color(0.3, 0.28, 0.26), 3)
			k.add_lathe(MeshKit.xf_at(Vector3(-0.05, -0.38, 0.05)), [Vector2(0.06, 0.0), Vector2(0.0, 0.04)], 6, Color(0.3, 0.28, 0.26))
			var lk := MeshKit.new()
			lk.add_blob(MeshKit.xf_at(Vector3(-0.05, -0.47, 0.05)), Vector3(0.05, 0.07, 0.05), Color(0.6, 0.95, 1.0, 1.0), 1, 0.0)
			_part(model.arm_l, lk, true)
			var l := OmniLight3D.new()
			l.light_color = Color(0.6, 0.9, 1.0)
			l.light_energy = 0.8
			l.omni_range = 3.0
			l.position = Vector3(-0.05, -0.47, 0.05)
			model.arm_l.add_child(l)
	var mi := _part(parent, k)
	if kind == "glasses":
		_glasses = mi
