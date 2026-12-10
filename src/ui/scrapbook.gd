class_name Scrapbook
extends CanvasLayer
## The scrapbook on the lectern by the cottage door: one page per released
## creature (portrait, name, species, personality and the quirks the keepers
## discovered, size, age, score and a few memorable moments). The first
## page belongs to the creature currently in care and is where it can be
## (re)named. Portraits are drawn live from the species and seed, so pages
## store no images. Keyboard: Left/Right turn pages, Esc closes.
## The host owns the entries; the guest sees a mirror (NetSync id "scrap").
## Milestone 004 adds sections (tabs, or Up/Down): Raised, Breeds (species,
## hybrids and wild critters), Special eggs, Places, Treasures and
## Encounters & reunions, read from the expedition Collection. Unknown
## entries show a silhouette or a soft hint instead of a spoiler.

signal rename_requested(new_name: String)

const PAPER := Color(0.98, 0.94, 0.84, 0.98)
const INK := Color(0.38, 0.25, 0.2)
const INK_SOFT := Color(0.55, 0.43, 0.36)
const SECTIONS := ["raised", "breeds", "eggs", "places", "treasures", "encounters"]
const SECTION_NAMES := {"raised": "Raised", "breeds": "Breeds", "eggs": "Special eggs", "places": "Places",
	"treasures": "Treasures", "encounters": "Encounters"}
const KIND_PAIRS := [["seed", "ingredient"], ["toy", "decor"], ["tool", "mineral"], ["belonging", "artefact"]]
const JOURNAL_PER_PAGE := 12

var entries: Array = []
var life: LifeCycle
var resolver: AssetResolver
var _page_snd: AudioStreamPlayer
var _page := 0
var _root: Control
var _left: VBoxContainer
var _right: VBoxContainer
var _page_label: Label
var _vp: SubViewport
var _pivot: Node3D
var _model: Node3D
var collection: Collection
var section := "raised"
var _tabs := {}
var _model_key := ""
var _name_edit: LineEdit
var _prev: Button
var _next: Button


func build(lc: LifeCycle) -> void:
	name = "Scrapbook"
	layer = 15
	life = lc
	visible = false
	_build_portrait_stage()
	_root = CenterContainer.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var book := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.55, 0.36, 0.26, 0.98)
	st.set_corner_radius_all(18)
	st.set_content_margin_all(12)
	st.shadow_color = Color(0.2, 0.12, 0.08, 0.3)
	st.shadow_size = 16
	book.add_theme_stylebox_override("panel", st)
	_root.add_child(book)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	book.add_child(outer)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 6)
	outer.add_child(tabs)
	for sec: String in SECTIONS:
		_tabs[sec] = _nav_button(tabs, SECTION_NAMES[sec], func() -> void: show_section(sec))
		(_tabs[sec] as Button).toggle_mode = true
	var spread := HBoxContainer.new()
	spread.add_theme_constant_override("separation", 4)
	outer.add_child(spread)
	_left = _page_box(spread)
	_right = _page_box(spread)
	var nav := HBoxContainer.new()
	nav.alignment = BoxContainer.ALIGNMENT_CENTER
	nav.add_theme_constant_override("separation", 14)
	outer.add_child(nav)
	_prev = _nav_button(nav, "◀ Previous", func() -> void: turn(-1))
	_page_label = Label.new()
	_page_label.add_theme_color_override("font_color", Color(1, 0.94, 0.82))
	_page_label.add_theme_font_size_override("font_size", 14)
	nav.add_child(_page_label)
	_next = _nav_button(nav, "Next ▶", func() -> void: turn(1))
	_nav_button(nav, "Close (Esc)", close)
	_page_snd = AudioStreamPlayer.new()
	_page_snd.volume_db = -6.0
	add_child(_page_snd)
	NetSync.reg(self, "scrap")


func _page_box(parent: Control) -> VBoxContainer:
	var pc := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = PAPER
	st.set_corner_radius_all(8)
	st.content_margin_left = 22
	st.content_margin_right = 22
	st.content_margin_top = 18
	st.content_margin_bottom = 18
	pc.add_theme_stylebox_override("panel", st)
	pc.custom_minimum_size = Vector2(360, 430)
	parent.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	pc.add_child(vb)
	return vb


func _nav_button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 15)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


## A tiny private stage for the portrait (own world, one light).
func _build_portrait_stage() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(300, 260)
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.93, 0.85)
	env.ambient_light_energy = 0.75
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.2
	sun.light_color = Color(1.0, 0.92, 0.8)
	sun.rotation = Vector3(deg_to_rad(-35.0), deg_to_rad(-30.0), 0.0)
	_vp.add_child(sun)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0.7, 2.75)
	cam.rotation.x = deg_to_rad(-6.0)
	cam.fov = 34.0
	_vp.add_child(cam)
	_pivot = Node3D.new()
	_vp.add_child(_pivot)


func _show_model(species: String, seed_value: int, size: float, pose: String, genes := {}) -> void:
	var key := "%s:%d:%s" % [species, seed_value, str(genes)]
	if key != _model_key:
		_model_key = key
		if _model:
			_model.queue_free()
		if CritterModel.KINDS.has(species):
			var cm := CritterModel.new()
			cm.build(species, seed_value)
			_model = cm
		else:
			var m := CreatureModel.new()
			m.build(species, seed_value, genes)
			_model = m
		_pivot.add_child(_model)
	# proportions follow the size; the frame always fits the creature
	_model.set("size", size)
	_model.set("pose", pose)
	_model.set("mood", 0.8)
	_model.rotation.y = deg_to_rad(-25.0)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS


# --- entries --------------------------------------------------------------------------
func add_entry(e: Dictionary) -> void:
	entries.append(e.duplicate(true))


func to_save() -> Array:
	return entries.duplicate(true)


func from_save(a: Array) -> void:
	entries = a.duplicate(true)


func net_state() -> Dictionary:
	return {"e": entries}


func net_apply(d: Dictionary) -> void:
	var e: Array = d.get("e", [])
	entries = e.duplicate(true)
	if visible:
		_render()


# --- browsing -------------------------------------------------------------------------
func show_section(sec: String) -> void:
	if sec == section:
		_render()
		return
	section = sec
	_page = 0 if sec != "raised" or _has_current() else maxi(0, _pages() - 1)
	_rustle()
	_render()


func open() -> void:
	visible = true
	section = "raised"
	# start at the current creature (if any), else the newest page
	_page = 0 if _has_current() else maxi(0, _pages() - 1)
	_rustle()
	_render()


func close() -> void:
	visible = false
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _name_edit and _name_edit.has_focus():
		_name_edit.release_focus()


func turn(step: int) -> void:
	var before := _page
	_page = clampi(_page + step, 0, maxi(0, _pages() - 1))
	if _page != before:
		_rustle()
	_render()


func _rustle() -> void:
	if _page_snd.stream == null and resolver:
		_page_snd.stream = resolver.get_audio("page_turn")
	if _page_snd.stream:
		_page_snd.pitch_scale = randf_range(0.92, 1.08)
		_page_snd.play()


func _has_current() -> bool:
	return life != null and life.creature != null and is_instance_valid(life.creature)


func _pages() -> int:
	match section:
		"breeds":
			return _breed_ids().size()
		"eggs", "places":
			return 1
		"treasures":
			return KIND_PAIRS.size()
		"encounters":
			var j := collection.journal.size() if collection else 0
			return 1 + maxi(0, ceili((j - JOURNAL_PER_PAGE) / float(JOURNAL_PER_PAGE * 2)))
	return entries.size() + (1 if _has_current() else 0)


func _process(delta: float) -> void:
	if visible and _model:
		_model.call("animate", delta, 0.0)
		_model.rotation.y = deg_to_rad(-25.0) + sin(Time.get_ticks_msec() / 1400.0) * 0.25


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("menu"):
		close()
		get_viewport().set_input_as_handled()
	elif _name_edit and _name_edit.has_focus():
		return
	elif event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		var i := SECTIONS.find(section) + (1 if event.is_action_pressed("ui_down") else -1)
		show_section(SECTIONS[posmod(i, SECTIONS.size())])
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_left"):
		turn(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		turn(1)
		get_viewport().set_input_as_handled()


func _render() -> void:
	for box in [_left, _right]:
		for ch in box.get_children():
			ch.queue_free()
	_name_edit = null
	var n := _pages()
	_prev.disabled = _page <= 0
	_next.disabled = _page >= n - 1
	_page_label.text = "Page %d of %d" % [_page + 1, n] if n > 0 else "An empty scrapbook"
	for sec: String in _tabs:
		(_tabs[sec] as Button).set_pressed_no_signal(sec == section)
	if section != "raised":
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		match section:
			"breeds":
				_render_breed(_breed_ids()[_page])
			"eggs":
				_render_eggs()
			"places":
				_render_places()
			"treasures":
				_render_treasures(KIND_PAIRS[_page])
			"encounters":
				_render_encounters()
		(_next if not _next.disabled else _prev).grab_focus.call_deferred()
		return
	if n == 0:
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_text(_left, "Our Scrapbook", 28, INK)
		_text(_left, "Every creature raised on this homestead gets a page here when it sets off in its balloon.", 15, INK_SOFT)
		_text(_right, "No pages yet.", 20, INK)
		_text(_right, "Hatch the egg, raise the little one, and one day wave it goodbye. Its page will be waiting.", 15, INK_SOFT)
		_prev.grab_focus.call_deferred()
		return
	if _has_current() and _page == 0:
		_render_current()
	else:
		_render_entry(entries[_page - (1 if _has_current() else 0)])
	(_next if not _next.disabled else _prev).grab_focus.call_deferred()


func _render_current() -> void:
	var c: Creature = life.creature
	_portrait(_left, c.species_id, c.creature_seed, c.height(), "happy")
	_text(_left, "Now in our care", 13, INK_SOFT, true)
	var hb := HBoxContainer.new()
	_left.add_child(hb)
	_name_edit = LineEdit.new()
	_name_edit.text = c.creature_name
	_name_edit.max_length = 18
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.add_theme_font_size_override("font_size", 18)
	_name_edit.text_submitted.connect(func(t: String) -> void: _rename(t))
	hb.add_child(_name_edit)
	var b := Button.new()
	b.text = "Name it"
	b.pressed.connect(func() -> void: _rename(_name_edit.text))
	hb.add_child(b)
	_text(_left, "%s · %s" % [Species.display_name(c.species_id), c.stage_name()], 15, INK_SOFT, true)
	if not c.genes.is_empty():
		var look := CreatureLook.describe(c.genes)
		if look != "":
			_text(_left, look, 13, INK_SOFT, true)
	_text(_right, "What we know so far", 20, INK)
	var quirks: Array = c.mind.discovered.values()
	_text(_right, "Seems %s." % c.mind.trait_name, 15, INK)
	if quirks.is_empty():
		_text(_right, "Still a mystery. Watch how it reacts to food, weather, cuddles and baths.", 14, INK_SOFT)
	for q in quirks:
		_text(_right, "• " + str(q).substr(0, 1).to_upper() + str(q).substr(1), 14, INK)
	_text(_right, "", 6, INK)
	_text(_right, "Height: %.1f m · Age: %s" % [c.height(), _age(c.needs.tracked_time)], 14, INK_SOFT)


func _render_entry(e: Dictionary) -> void:
	_portrait(_left, str(e.get("species", "fluffle")), int(e.get("seed", 0)), float(e.get("height", 1.0)), "happy", e.get("genes", {}))
	_text(_left, str(e.get("name", "?")), 28, INK, true)
	_text(_left, "%s · released %s" % [Species.display_name(str(e.get("species", ""))), str(e.get("date", ""))], 14, INK_SOFT, true)
	var stars := int(e.get("stars", 0))
	_text(_left, "★".repeat(stars) + "☆".repeat(5 - stars) + "   %d / 100" % int(e.get("score", 0)), 20, Color(0.85, 0.55, 0.2), true)
	_text(_right, "Personality", 18, INK)
	_text(_right, "A %s soul." % str(e.get("trait", "curious")), 15, INK)
	for q in e.get("quirks", []):
		_text(_right, "• " + str(q).substr(0, 1).to_upper() + str(q).substr(1), 14, INK)
	if str(e.get("favourite", "")) != "":
		_text(_right, "• Favourite food: %s" % e["favourite"], 14, INK)
	_text(_right, "Grew to %.1f m tall in %s." % [float(e.get("height", 1.0)), _age(float(e.get("age", 0.0)))], 14, INK_SOFT)
	_text(_right, "Memorable moments", 18, INK)
	var ev: Array = e.get("events", [])
	if ev.is_empty():
		ev = ["A quiet, contented life."]
	for x in ev:
		_text(_right, "• " + str(x), 14, INK)


func _portrait(box: VBoxContainer, species: String, seed_value: int, height: float, pose: String, genes := {}, hidden := false) -> void:
	_show_model(species, seed_value, height, pose, genes)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var frame := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.84, 0.9, 0.95)
	st.border_color = Color(1, 1, 1)
	st.set_border_width_all(6)
	st.set_corner_radius_all(4)
	frame.add_theme_stylebox_override("panel", st)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	frame.rotation = deg_to_rad(-1.5)
	box.add_child(frame)
	var tr := TextureRect.new()
	tr.texture = _vp.get_texture()
	tr.custom_minimum_size = Vector2(_vp.size)
	if hidden:
		tr.modulate = Color(0.16, 0.12, 0.12, 0.85)   # a silhouette: something is out there...
	frame.add_child(tr)


func _text(box: Control, t: String, size: int, col: Color, center := false) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	return l


func _rename(t: String) -> void:
	var nm := t.strip_edges().substr(0, 18)
	if nm == "":
		return
	rename_requested.emit(nm)
	if _name_edit:
		_name_edit.release_focus()


## Simulated care time in friendly words.
static func _age(seconds: float) -> String:
	var m := int(seconds / 60.0)
	if m < 1:
		return "under a minute"
	if m < 60:
		return "%d minute%s" % [m, "" if m == 1 else "s"]
	return "%d h %02d min" % [m / 60, m % 60]


# --- Milestone 004 sections --------------------------------------------------------------
func _breed_ids() -> Array:
	return Species.all_ids() + CritterModel.KINDS.keys()


## How well the keepers know a species: "hatched" (raised one), "wild" (met
## one) or "" (only rumours).
func _known(id: String) -> String:
	for e: Dictionary in entries:
		if str(e.get("species", "")) == id:
			return "hatched"
	if _has_current() and life.creature.species_id == id:
		return "hatched"
	return str(collection.species_seen.get(id, "")) if collection else ""


func _render_breed(id: String) -> void:
	var known := _known(id)
	var critter := CritterModel.KINDS.has(id)
	var hybrid := Species.is_hybrid(id)
	_portrait(_left, id, 7, 0.9 if critter else 1.0, "happy", {}, known == "")
	var title := CritterModel.display_name(id) if critter else Species.display_name(id)
	_text(_left, title if known != "" else "? ? ?", 26, INK, true)
	var tag := "Wild critter" if critter else ("Hybrid breed" if hybrid else "Homestead species")
	_text(_left, tag, 14, INK_SOFT, true)
	_text(_right, "Notes", 20, INK)
	if known == "":
		_text(_right, "Not met yet.", 15, INK_SOFT)
		if hybrid:
			var parents: Array = Species.info(id).get("parents", [])
			var learned := collection != null and Breeding.pair_key(str(parents[0]), str(parents[1])) in collection.know
			if learned:
				_text(_right, "Breeding notes: a %s and a %s, happy together on an expedition..." % [Species.display_name(str(parents[0])), Species.display_name(str(parents[1]))], 14, INK)
			else:
				_text(_right, "Rumour has it two different creatures, both content and trusting, sometimes start a family out in the wild. The egg specialist in the village knows more.", 14, INK_SOFT)
		else:
			_text(_right, "Said to live in: %s." % _where_wild(id), 14, INK_SOFT)
		return
	var blurb := str(CritterModel.KINDS[id].get("blurb", "")) if critter else str(Species.info(id).get("blurb", ""))
	_text(_right, blurb, 15, INK)
	if hybrid:
		var p: Array = Species.info(id).get("parents", [])
		_text(_right, "Parents: %s + %s" % [Species.display_name(str(p[0])), Species.display_name(str(p[1]))], 14, INK)
	_text(_right, "Raised on our homestead." if known == "hatched" else "Met in the wild.", 14, INK_SOFT)
	var raised := 0
	for e: Dictionary in entries:
		if str(e.get("species", "")) == id:
			raised += 1
	if raised > 0:
		_text(_right, "Pages in this book: %d" % raised, 14, INK_SOFT)
	var where := _where_wild(id)
	if where != "somewhere beyond the hills":
		_text(_right, "Lives wild in: %s." % where, 14, INK_SOFT)


func _where_wild(id: String) -> String:
	var at := []
	for d: String in Destinations.IDS:
		var info := Destinations.info(d)
		if id in info.get("wild", []) or str(info.get("critter", "")) == id:
			at.append(Destinations.display_name(d) if collection and collection.is_unlocked(d) else "a place not yet on our map")
	return ", ".join(at) if not at.is_empty() else "somewhere beyond the hills"


func _render_eggs() -> void:
	_text(_left, "Special eggs", 24, INK)
	_text(_left, "Glowing eggs found on expeditions, ordered from the egg cart or laid by a happy family.", 13, INK_SOFT)
	var bred := int(collection.eggs_found.get("bred", 0)) if collection else 0
	for i in SpecialEggs.IDS.size():
		var k: String = SpecialEggs.IDS[i]
		var box := _left if i < 2 else _right
		var n := int(collection.eggs_found.get(k, 0)) if collection else 0
		var info := SpecialEggs.info(k)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		box.add_child(row)
		var sw := Swatch.new()
		sw.egg = true
		sw.color = info["base"] if n > 0 else Color(0.78, 0.72, 0.64)
		sw.glow = info["glow"] if n > 0 else Color(0, 0, 0, 0)
		sw.unknown = n == 0
		row.add_child(sw)
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(vb)
		_text(vb, str(info["name"]) if n > 0 else "An unknown glow", 16, INK)
		if n > 0:
			_text(vb, "Found %d · %s" % [n, info["hint"]], 12, INK_SOFT)
		else:
			_text(vb, str(info["clue"]), 12, INK_SOFT)
	_text(_right, "Family eggs from breeding: %d" % bred, 14, INK)


func _render_places() -> void:
	_text(_left, "Places we have been", 24, INK)
	for i in Destinations.IDS.size():
		var d: String = Destinations.IDS[i]
		var box := _left if i < 2 else _right
		var info := Destinations.info(d)
		var open := collection != null and collection.is_unlocked(d)
		var visits := int(collection.visited.get(d, 0)) if collection else 0
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		box.add_child(row)
		var sw := Swatch.new()
		sw.color = info["icon"] if open else Color(0.7, 0.66, 0.6)
		sw.unknown = not open
		row.add_child(sw)
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(vb)
		_text(vb, str(info["name"]) if open else "A mysterious place", 17, INK)
		if open:
			_text(vb, str(info["blurb"]), 12, INK_SOFT)
			_text(vb, "Visited %d time%s." % [visits, "" if visits == 1 else "s"] if visits > 0 else "On the map, not visited yet.", 12, INK)
		else:
			_text(vb, str(info["hint"]), 12, INK_SOFT)


func _render_treasures(kinds: Array) -> void:
	for side in 2:
		var kind: String = kinds[side]
		var box := _left if side == 0 else _right
		_text(box, str(Loot.KIND_LABELS[kind]), 22, INK)
		_text(box, str(Loot.KIND_USES[kind]), 12, INK_SOFT)
		for id: String in Loot.ITEMS:
			if Loot.kind_of(id) != kind:
				continue
			var n := int(collection.finds.get(id, 0)) if collection else 0
			var info := Loot.info(id)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			box.add_child(row)
			var sw := Swatch.new()
			sw.small = true
			sw.color = info.get("color", Color.WHITE) if n > 0 else Color(0.8, 0.75, 0.68)
			sw.glow = Color(1, 0.9, 0.5) if n > 0 and Loot.is_rare(id) else Color(0, 0, 0, 0)
			sw.unknown = n == 0
			row.add_child(sw)
			var t := "%s  ×%d" % [info["name"], n] if n > 0 else "? ? ?  (%s)" % _item_hint(id)
			var l := _text(row, t, 13, INK if n > 0 else INK_SOFT)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if n > 0:
				l.tooltip_text = str(info.get("blurb", ""))
				l.mouse_filter = Control.MOUSE_FILTER_PASS


func _item_hint(id: String) -> String:
	var where: Array = Loot.info(id).get("where", [])
	if where.is_empty():
		return "someone may give you this"
	return "perhaps in %s" % (Destinations.display_name(str(where[0])) if collection and collection.is_unlocked(str(where[0])) else "an undiscovered place")


func _render_encounters() -> void:
	var j: Array = collection.journal if collection else []
	var newest := j.duplicate()
	newest.reverse()
	if _page == 0:
		_text(_left, "Encounters & reunions", 22, INK)
		var reunions: Dictionary = collection.reunions if collection else {}
		if reunions.is_empty():
			_text(_left, "Creatures we said goodbye to still roam the wide world. Who knows, we might meet one again on an expedition.", 13, INK_SOFT)
		else:
			_text(_left, "Old friends met again", 16, INK)
			for nm: String in reunions:
				_text(_left, "♥ %s  (%d time%s)" % [nm, int(reunions[nm]), "" if int(reunions[nm]) == 1 else "s"], 14, INK)
		var friends := 0
		for k in (collection.befriended if collection else {}):
			friends += 1 if float(collection.befriended[k]) > 0.0 else 0
		_text(_left, "Wild friendships: %d" % friends, 14, INK)
		var met: Dictionary = collection.met if collection else {}
		_text(_left, "Villagers and travellers we know", 16, INK)
		if met.is_empty():
			_text(_left, "Nobody yet. Say hello to the locals!", 13, INK_SOFT)
		for id: String in met:
			var who: Dictionary = Npc.PEOPLE.get(id, {})
			_text(_left, "• %s, %s" % [who.get("name", id.capitalize()), str(who.get("role", "")).to_lower()], 13, INK)
		_journal(_right, newest.slice(0, JOURNAL_PER_PAGE), "Recent moments")
	else:
		var start := JOURNAL_PER_PAGE + (_page - 1) * JOURNAL_PER_PAGE * 2
		_journal(_left, newest.slice(start, start + JOURNAL_PER_PAGE), "Earlier")
		_journal(_right, newest.slice(start + JOURNAL_PER_PAGE, start + JOURNAL_PER_PAGE * 2), "")


func _journal(box: VBoxContainer, items: Array, title: String) -> void:
	if title != "":
		_text(box, title, 18, INK)
	if items.is_empty() and title == "Recent moments":
		_text(box, "Nothing written yet. Go out and explore together!", 13, INK_SOFT)
	for e: Dictionary in items:
		_text(box, "• %s" % str(e.get("text", "")), 13, INK)


## A little drawn sticker: an egg, a round token, or a question mark.
class Swatch extends Control:
	var color := Color.WHITE
	var glow := Color(0, 0, 0, 0)
	var egg := false
	var small := false
	var unknown := false

	func _ready() -> void:
		custom_minimum_size = Vector2(18, 18) if small else Vector2(44, 52 if egg else 44)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.42
		if glow.a > 0.0:
			for i in 4:
				draw_circle(c, r * (1.5 - i * 0.12), Color(glow.r, glow.g, glow.b, 0.08 + i * 0.05))
		if egg:
			var pts := PackedVector2Array()
			for i in 32:
				var a := TAU * i / 32.0
				var sy := sin(a)
				var w := r * 0.82 * (1.0 - 0.18 * -sy)
				pts.append(c + Vector2(cos(a) * w, sy * r * 1.1))
			draw_colored_polygon(pts, color)
			pts.append(pts[0])
			draw_polyline(pts, color.darkened(0.35), 1.5, true)
		else:
			draw_circle(c, r, color)
			draw_arc(c, r, 0.0, TAU, 24, color.darkened(0.35), 1.2, true)
		if unknown:
			var f := ThemeDB.fallback_font
			var fs := 12 if small else 22
			draw_string(f, c + Vector2(-fs * 0.28, fs * 0.36), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.45, 0.36, 0.3))
